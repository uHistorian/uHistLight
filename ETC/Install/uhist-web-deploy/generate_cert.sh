#!/bin/bash
#################################################################################
#
#   UHistorian TLS certificate generator
#
#   Title:      generate_cert.sh
#   By:         M.Daigle
#   Date:       May 3, 2026
#
#   Generates a self-signed TLS certificate (valid 10 years by default) whose
#   Subject Alternative Names (SAN) cover the host name, localhost, the IP
#   addresses of the machine and any extra name or address given with --alt.
#   The certificate is used by Apache to serve the REST service over HTTPS
#   (and is the file copied to the iPhone for the DataView app).
#
#   Modified by     Date         Comments
#   M. Daigle       23DEC2026    No more manual editing: host name and IP
#                                addresses are detected, extra names come from
#                                --alt. Runs as root (no sudo inside). An
#                                existing certificate is kept unless --force,
#                                because replacing it means installing the new
#                                file again on every client (iPhone).
#
#   Usage:  sudo ./generate_cert.sh [options]
#     --host NAME     Main name (CN and first DNS name)  (default: short host name)
#     --alt VALUE     Extra DNS name or IP address (DDNS name, public IP...).
#                     Can be repeated.
#     --no-detect     Do not add the IP addresses of this machine automatically
#     --days N        Validity in days                   (default: 3650)
#     --dir DIR       Where the certificate is installed (default: /etc/ssl/uhistorian)
#     --force         Replace an existing certificate (the old one is kept as
#                     uhistorian.crt.old.<date>); clients must install the new file
#     -h, --help      This help
#
#   Files (DIR): uhistorian.crt (644, public, copied to the clients)
#                uhistorian.key (600, private, never leaves this machine)
#                openssl.cnf    (the SAN list used)
#
#################################################################################

set -Eeuo pipefail

HOST_NAME="$(hostname -s)"
CERT_DIR="/etc/ssl/uhistorian"
DAYS_VALID=3650
DETECT=1
FORCE=0
ALTS=()

die() { echo "ERROR: $*" >&2; exit 1; }

while (( $# )); do
    case "$1" in
        --host)      HOST_NAME="${2:?missing value for --host}"; shift 2 ;;
        --alt)       ALTS+=("${2:?missing value for --alt}"); shift 2 ;;
        --no-detect) DETECT=0; shift ;;
        --days)      DAYS_VALID="${2:?missing value for --days}"; shift 2 ;;
        --dir)       CERT_DIR="${2:?missing value for --dir}"; shift 2 ;;
        --force)     FORCE=1; shift ;;
        -h|--help)   sed -n '/^#   Usage:/,/^#   Files/p' "$0" | sed '$d' | sed '$d' | sed 's/^#   \{0,1\}//'; exit 0 ;;
        *)           die "Unknown option: $1 (use --help)" ;;
    esac
done

[[ ${EUID} -eq 0 ]] || die "Run as root (sudo $0)."
command -v openssl >/dev/null || die "openssl is not installed."
[[ "${DAYS_VALID}" =~ ^[0-9]+$ ]] && (( DAYS_VALID >= 1 )) || die "--days must be a positive integer."
[[ "${HOST_NAME}" =~ ^[A-Za-z0-9]([A-Za-z0-9.-]{0,62})$ ]] || die "Invalid host name: ${HOST_NAME}"

CRT="${CERT_DIR}/uhistorian.crt"
KEY="${CERT_DIR}/uhistorian.key"

if [[ -s "${CRT}" && -s "${KEY}" && ${FORCE} -eq 0 ]]; then
    echo "Certificate already present: ${CRT} (kept; use --force to replace it)."
    echo "Names: $(openssl x509 -in "${CRT}" -noout -ext subjectAltName 2>/dev/null | tail -n +2 | tr -d ' \n')"
    exit 0
fi

# ---------------------------------------------------------------------------
# Collect the names: DNS entries and IP entries, without duplicates
# ---------------------------------------------------------------------------
is_ip() { [[ "$1" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; }
declare -A SEEN=()
DNS_LIST=(); IP_LIST=()
add_name() {
    local v="$1"
    [[ -n "${v}" && -z "${SEEN[${v}]:-}" ]] || return 0
    if is_ip "${v}"; then
        local o; IFS=. read -ra o <<<"${v}"
        for x in "${o[@]}"; do (( 10#${x} <= 255 )) || die "Invalid IP address: ${v}"; done
        IP_LIST+=("${v}")
    else
        [[ "${v}" =~ ^[A-Za-z0-9]([A-Za-z0-9.-]{0,251})$ ]] || die "Invalid name: ${v}"
        DNS_LIST+=("${v}")
    fi
    SEEN["${v}"]=1
}

add_name "${HOST_NAME}"
add_name "localhost"
if (( DETECT )); then
    # IPv4 addresses of this machine (loopback is added below; docker/bridge
    # interfaces are not interesting for clients)
    for ip in $(hostname -I 2>/dev/null || true); do
        is_ip "${ip}" && add_name "${ip}"
    done
fi
add_name "127.0.0.1"
for a in "${ALTS[@]}"; do add_name "${a}"; done

# ---------------------------------------------------------------------------
# Generate in a private temporary directory, then install atomically
# ---------------------------------------------------------------------------
WORK="$(mktemp -d)"
trap 'rm -rf "${WORK}"' EXIT
chmod 700 "${WORK}"

{
    cat <<EOF
[req]
distinguished_name = req_distinguished_name
x509_extensions = v3_req
prompt = no

[req_distinguished_name]
O  = UHistorian
CN = ${HOST_NAME}

[v3_req]
# CA:TRUE is required so this self-signed cert can act as its own trust
# anchor when distributed to clients. With OpenSSL 3.0+ (Ubuntu 24.04),
# a cert marked CA:FALSE cannot be trusted as a root even when pinned
# explicitly: Python requests rejects it with "self-signed certificate".
basicConstraints = critical, CA:TRUE
keyUsage = critical, digitalSignature, keyEncipherment, keyCertSign
extendedKeyUsage = serverAuth
subjectAltName = @alt_names

[alt_names]
EOF
    n=1; for d in "${DNS_LIST[@]}"; do echo "DNS.${n} = ${d}"; n=$((n + 1)); done
    n=1; for i in "${IP_LIST[@]}";  do echo "IP.${n} = ${i}";  n=$((n + 1)); done
} > "${WORK}/openssl.cnf"

openssl genrsa -out "${WORK}/uhistorian.key" 4096 2>/dev/null
openssl req -new -x509 -key "${WORK}/uhistorian.key" -out "${WORK}/uhistorian.crt" \
    -days "${DAYS_VALID}" -config "${WORK}/openssl.cnf" -extensions v3_req

# sanity checks before touching the installed files
openssl x509 -in "${WORK}/uhistorian.crt" -noout -checkend 86400 >/dev/null \
    || die "The generated certificate is not valid (check the system clock)."
[[ "$(openssl x509 -in "${WORK}/uhistorian.crt" -noout -pubkey)" == "$(openssl pkey -in "${WORK}/uhistorian.key" -pubout)" ]] \
    || die "The certificate does not match its private key."

install -d -m 755 -o root -g root "${CERT_DIR}"
STAMP="$(date +%Y%m%d%H%M%S)"
if [[ -e "${CRT}" || -e "${KEY}" ]]; then
    [[ -e "${CRT}" ]] && install -m 644 -o root -g root "${CRT}" "${CRT}.old.${STAMP}"
    [[ -e "${KEY}" ]] && install -m 600 -o root -g root "${KEY}" "${KEY}.old.${STAMP}"
    echo "Previous certificate kept as ${CRT}.old.${STAMP}"
fi
install -m 600 -o root -g root "${WORK}/uhistorian.key" "${KEY}"
install -m 644 -o root -g root "${WORK}/uhistorian.crt" "${CRT}"
install -m 644 -o root -g root "${WORK}/openssl.cnf"   "${CERT_DIR}/openssl.cnf"

echo
echo "Certificate generated:"
echo "  ${CRT}   (public: the file to copy to the clients)"
echo "  ${KEY}   (private: stays on this machine)"
echo "Valid until : $(openssl x509 -in "${CRT}" -noout -enddate | cut -d= -f2)"
echo "Fingerprint : $(openssl x509 -in "${CRT}" -noout -fingerprint -sha256 | cut -d= -f2)"
echo "Names       : $(openssl x509 -in "${CRT}" -noout -ext subjectAltName | tail -n +2 | tr -d ' \n')"
echo
echo "Apache must be restarted to use a new certificate (sudo systemctl restart apache2)."
echo "Clients (iPhone...) must install this file again; the address used by the"
echo "app must be one of the names above."
