#!/usr/bin/env bash
#
# deploy_rest.sh
#
# Deploys the uHistorian REST service (Flask, used by the DataView iPhone app)
# behind Apache over HTTPS (mod_wsgi, port 443). Run it AFTER the database
# deployment, deploy_uhist.sh and deploy_uhistorian_web.sh: it reuses the web
# virtual environment (/UHist/WEB/venv), the group "uhsecrets" and the SQL
# password of the login uhdb_rest.
#
#   1. Apache modules ssl, headers and wsgi
#   2. self-signed TLS certificate (generate_cert.sh), kept if it already exists
#   3. JWT signing key /etc/uhistorian/rest/jwt_secret (root:uhsecrets 640),
#      generated, never displayed, kept if it already exists
#   4. checks that the web user (www-data) reads what REST.py needs:
#      the JWT key, the SQL password of uhdb_rest and UHistLib (/UHist/BIN/Lib)
#   5. Apache virtual host "uhistorian-ssl" (port 443 only, Django keeps port 80)
#   6. firewall (UFW, only if it is active) and a test of /login
#
# REST.py itself is not started by a service: Apache loads it (REST.wsgi).
# The script is idempotent: it can be run again after an update.
#
# Modified by     Date         Comments
# M. Daigle       23DEC2026    First version (replaces the manual steps of the
#                              REST deployment).
#
# Usage:  sudo ./deploy_rest.sh [options]      (see --help)

set -Eeuo pipefail
trap 'rc=$?; echo "ERROR: command failed at line ${LINENO} (exit ${rc}). See ${LOG_FILE:-the output above}." >&2' ERR

# --------------------------------------------------------------------------
# Defaults (override with options or environment variables)
# --------------------------------------------------------------------------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WEB_DIR="${UHIST_WEB_DIR:-/UHist/WEB}"
VENV_DIR="${WEB_DIR}/venv"
REST_DIR="${WEB_DIR}/FLASK/REST"
LIB_DIR="${UHIST_LIB_DIR:-/UHist/BIN/Lib}"
SECRETS_DIR="${UHIST_SECRETS_DIR:-/etc/uhistorian}"
SECRETS_GROUP="uhsecrets"
WEB_USER="www-data"
CERT_DIR="/etc/ssl/uhistorian"
SITE_NAME="uhistorian-ssl"
VHOST_FILE="/etc/apache2/sites-available/${SITE_NAME}.conf"
SERVER_NAME="$(hostname -s)"
WSGI_PROCESSES=2
WSGI_THREADS=15
LOG_FILE="/var/log/uhistorian-rest-deploy.log"
ERROR_LOG="/var/log/apache2/uhrest_error.log"

DRY_RUN=0
SKIP_APT=0
SKIP_FIREWALL=0
REGEN_CERT=0
RESET_JWT=0
ALTS=()

usage() {
    cat <<EOF
Usage: sudo $0 [options]

  --server-name NAME  Name of the server (Apache ServerName and main name of the
                      certificate; default: ${SERVER_NAME})
  --alt VALUE         Extra DNS name or IP address written in the certificate
                      (DDNS name, public IP...). Can be repeated.
  --regen-cert        Replace the existing certificate. The new file must be
                      installed again on every iPhone.
  --reset-jwt         Generate a new JWT key (every DataView session ends)
  --skip-apt          Do not install apt packages
  --skip-firewall     Do not open port 443 in UFW
  --dry-run           Print what would be done, change nothing
  -h, --help          This help
EOF
}

while (( $# )); do
    case "$1" in
        --server-name)   SERVER_NAME="${2:?missing value for --server-name}"; shift 2 ;;
        --alt)           ALTS+=("${2:?missing value for --alt}"); shift 2 ;;
        --regen-cert)    REGEN_CERT=1; shift ;;
        --reset-jwt)     RESET_JWT=1; shift ;;
        --skip-apt)      SKIP_APT=1; shift ;;
        --skip-firewall) SKIP_FIREWALL=1; shift ;;
        --dry-run)       DRY_RUN=1; shift ;;
        -h|--help)       usage; exit 0 ;;
        *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
    esac
done

JWT_FILE="${SECRETS_DIR}/rest/jwt_secret"
SQL_REST_FILE="${SECRETS_DIR}/sql/uhdb_rest"
CRT="${CERT_DIR}/uhistorian.crt"

# --------------------------------------------------------------------------
# Helpers
# --------------------------------------------------------------------------
STEP=0
step() { STEP=$((STEP + 1)); printf '\n==> [%d] %s\n' "${STEP}" "$*"; }
log()  { printf '    %s\n' "$*"; }
warn() { printf '    WARNING: %s\n' "$*" >&2; }
die()  { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

# need <description> <condition...>: fatal, except in dry-run mode (warning only)
need() {
    local msg="$1"; shift
    if ! "$@"; then
        if (( DRY_RUN )); then warn "(dry-run) ${msg}"; else die "${msg}"; fi
    fi
}

# run <command...>: execute, or only print in dry-run mode
run() {
    if (( DRY_RUN )); then
        printf '    [dry-run]'; printf ' %q' "$@"; printf '\n'
    else
        "$@"
    fi
}

as_web() { runuser -u "${WEB_USER}" -- "$@"; }

if (( ! DRY_RUN )); then
    [[ ${EUID} -eq 0 ]] || die "Run this script as root (sudo)."
    mkdir -p "$(dirname "${LOG_FILE}")"
    exec > >(tee -a "${LOG_FILE}") 2>&1
    printf '\n===== uHistorian REST deployment, %s =====\n' "$(date -Is)"
fi

[[ "${SERVER_NAME}" =~ ^[A-Za-z0-9]([A-Za-z0-9.-]{0,62})$ ]] || die "Invalid --server-name: ${SERVER_NAME}"

# --------------------------------------------------------------------------
step "Preflight checks"
# --------------------------------------------------------------------------
if [[ -r /etc/os-release ]]; then
    # shellcheck disable=SC1091
    . /etc/os-release
    if [[ "${ID:-}" != "ubuntu" || "${VERSION_ID:-}" != "24.04" ]]; then
        warn "Designed for Ubuntu 24.04; this is ${PRETTY_NAME:-unknown}."
    fi
fi
need "${REST_DIR}/REST.py not found." test -f "${REST_DIR}/REST.py"
need "${REST_DIR}/REST.wsgi not found." test -f "${REST_DIR}/REST.wsgi"
need "${VENV_DIR}/bin/python not found: run deploy_uhistorian_web.sh first." test -x "${VENV_DIR}/bin/python"
need "${LIB_DIR}/UHistLib.py not found (REST.py imports it)." test -f "${LIB_DIR}/UHistLib.py"
need "Group ${SECRETS_GROUP} does not exist: run the database deployment and deploy_uhist.sh first." \
     getent group "${SECRETS_GROUP}"
need "${SQL_REST_FILE} not found: run the database deployment first." test -f "${SQL_REST_FILE}"
need "${SCRIPT_DIR}/generate_cert.sh not found." test -f "${SCRIPT_DIR}/generate_cert.sh"
if [[ -x "${VENV_DIR}/bin/python" ]]; then
    "${VENV_DIR}/bin/python" -c 'import flask, flask_restful, jwt, pyodbc, django' 2>/dev/null \
        || need "The web virtual environment lacks Flask, Flask-RESTful, PyJWT, pyodbc or Django." false
fi
log "Server name : ${SERVER_NAME}"
log "REST code   : ${REST_DIR}"
log "Virtual env : ${VENV_DIR}"
(( DRY_RUN )) && log "DRY RUN: nothing will be changed."

# --------------------------------------------------------------------------
step "System packages and Apache modules"
# --------------------------------------------------------------------------
if (( SKIP_APT )); then
    log "Packages skipped (--skip-apt)."
else
    export DEBIAN_FRONTEND=noninteractive
    run apt-get update
    run apt-get install -y --no-install-recommends apache2 libapache2-mod-wsgi-py3 openssl acl python3 curl
fi
run a2enmod ssl headers wsgi
if (( ! DRY_RUN )) && command -v a2query >/dev/null 2>&1 && a2query -s default-ssl >/dev/null 2>&1; then
    warn "The Apache site default-ssl is enabled and also listens on port 443: disable it (a2dissite default-ssl) if REST does not answer."
fi

# --------------------------------------------------------------------------
step "TLS certificate (${CERT_DIR})"
# --------------------------------------------------------------------------
cert_args=(--host "${SERVER_NAME}" --dir "${CERT_DIR}")
for a in "${ALTS[@]}"; do cert_args+=(--alt "${a}"); done
(( REGEN_CERT )) && cert_args+=(--force)
run bash "${SCRIPT_DIR}/generate_cert.sh" "${cert_args[@]}"
if (( ! DRY_RUN )); then
    if ! openssl x509 -in "${CRT}" -noout -ext subjectAltName 2>/dev/null | grep -q "DNS:${SERVER_NAME}\b"; then
        warn "The existing certificate does not contain the name ${SERVER_NAME}. Use --regen-cert if clients connect with that name."
    fi
fi

# --------------------------------------------------------------------------
step "JWT signing key (${JWT_FILE})"
# --------------------------------------------------------------------------
if (( DRY_RUN )); then
    log "[dry-run] would create ${SECRETS_DIR}/rest (root:${SECRETS_GROUP} 750) and the key (root:${SECRETS_GROUP} 640)."
else
    install -d -o root -g "${SECRETS_GROUP}" -m 750 "${SECRETS_DIR}/rest"
    if [[ -s "${JWT_FILE}" ]] && (( ! RESET_JWT )); then
        log "${JWT_FILE}: kept (use --reset-jwt to replace; every session would end)."
    else
        # The key goes straight into the file, it is never displayed.
        ( umask 077; python3 -c 'import secrets, sys; sys.stdout.write(secrets.token_urlsafe(64))' > "${JWT_FILE}" )
        log "${JWT_FILE}: generated."
    fi
    chown root:"${SECRETS_GROUP}" "${JWT_FILE}"
    chmod 640 "${JWT_FILE}"
fi

# --------------------------------------------------------------------------
step "Access of ${WEB_USER} to the secrets and to UHistLib"
# --------------------------------------------------------------------------
if (( DRY_RUN )); then
    log "[dry-run] would add ${WEB_USER} to ${SECRETS_GROUP} if needed, then check that it reads the JWT key,"
    log "[dry-run] ${SQL_REST_FILE} and ${LIB_DIR}/UHistLib.py (an ACL is added only if it cannot)."
else
    if ! id -nG "${WEB_USER}" | tr ' ' '\n' | grep -qx "${SECRETS_GROUP}"; then
        usermod -aG "${SECRETS_GROUP}" "${WEB_USER}"
        log "${WEB_USER} added to group ${SECRETS_GROUP} (Apache is restarted below)."
    fi
    # Group membership of a running process only changes at its restart: test with a fresh login.
    for f in "${JWT_FILE}" "${SQL_REST_FILE}"; do
        as_web test -r "${f}" \
            || die "${WEB_USER} cannot read ${f}: expected root:${SECRETS_GROUP}, mode 640, and traversable parent directories."
    done
    log "JWT key and uhdb_rest password readable by ${WEB_USER}."

    if ! as_web test -r "${LIB_DIR}/UHistLib.py"; then
        log "${WEB_USER} cannot read ${LIB_DIR}: adding an ACL (owner, group and mode unchanged)."
        d="${LIB_DIR}"
        while [[ "${d}" != "/" ]]; do
            d="$(dirname "${d}")"
            [[ "${d}" == "/" ]] && break
            setfacl -m "u:${WEB_USER}:x" "${d}"
        done
        setfacl -R -m "u:${WEB_USER}:rX" "${LIB_DIR}"
        as_web test -r "${LIB_DIR}/UHistLib.py" || die "${WEB_USER} still cannot read ${LIB_DIR}/UHistLib.py (check: namei -l ${LIB_DIR}/UHistLib.py)."
    fi
    log "UHistLib readable by ${WEB_USER}."
fi

# --------------------------------------------------------------------------
step "Apache virtual host (${SITE_NAME}, port 443)"
# --------------------------------------------------------------------------
vhost_tmp="$(mktemp)"
cat > "${vhost_tmp}" <<EOF
# ${VHOST_FILE}
# Written by deploy_rest.sh: edit the script (or re-run it with options), not this file.
#
# Apache vhost of the uHistorian REST service (DataView app). mod_wsgi embeds
# Flask directly in Apache (no service of its own). HTTPS is terminated here
# with the self-signed certificate of generate_cert.sh.
#
# This vhost serves ONLY port 443. Port 80 belongs to the Django site
# (virtual host "uhistorian"). Clients must use https:// explicitly.

<VirtualHost *:443>
    # Must be one of the names of the certificate (generate_cert.sh --host).
    ServerName ${SERVER_NAME}
    ServerAdmin admin@localhost

    # ----- TLS / self-signed certificate -----
    SSLEngine on
    SSLCertificateFile      ${CERT_DIR}/uhistorian.crt
    SSLCertificateKeyFile   ${CERT_DIR}/uhistorian.key

    # Modern TLS configuration (Mozilla "intermediate" profile)
    SSLProtocol             all -SSLv3 -TLSv1 -TLSv1.1
    SSLCipherSuite          ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-RSA-AES128-GCM-SHA256:ECDHE-ECDSA-AES256-GCM-SHA384:ECDHE-RSA-AES256-GCM-SHA384:ECDHE-ECDSA-CHACHA20-POLY1305:ECDHE-RSA-CHACHA20-POLY1305
    SSLHonorCipherOrder     off
    SSLSessionTickets       off

    # ----- Security headers -----
    Header always set X-Content-Type-Options "nosniff"
    Header always set X-Frame-Options "DENY"
    Header always set Referrer-Policy "no-referrer"
    # HSTS: enable ONLY when every client has installed the certificate.
    # Header always set Strict-Transport-Security "max-age=31536000"

    # ----- Dedicated logs, outside /UHist -----
    # REST.py messages (stderr) and tracebacks go to the error log.
    ErrorLog  \${APACHE_LOG_DIR}/uhrest_error.log
    CustomLog \${APACHE_LOG_DIR}/uhrest_access.log combined
    LogLevel  warn

    # ----- Request size limit (1 MB) -----
    LimitRequestBody 1048576

    # ----- WSGI -----
    # Flask runs in a dedicated process pool as ${WEB_USER}. It reads:
    #  - the JWT key and the uhdb_rest password as a member of group ${SECRETS_GROUP}
    #    (/etc/uhistorian/rest/jwt_secret and /etc/uhistorian/sql/uhdb_rest, mode 640);
    #  - UHistLib in ${LIB_DIR} through the read permission of "others" or an ACL.
    # python-home is the virtual environment of the Django site.
    WSGIDaemonProcess uhrest python-home=${VENV_DIR} processes=${WSGI_PROCESSES} threads=${WSGI_THREADS} display-name=%{GROUP} user=${WEB_USER} group=${WEB_USER}
    WSGIProcessGroup uhrest
    WSGIApplicationGroup %{GLOBAL}
    WSGIScriptAlias / ${REST_DIR}/REST.wsgi

    # Required for JWT: Apache strips the Authorization header by default.
    WSGIPassAuthorization On

    <Directory ${REST_DIR}/>
        Require all granted
    </Directory>
</VirtualHost>
EOF

if (( DRY_RUN )); then
    log "[dry-run] would install ${VHOST_FILE}:"
    sed 's/^/        /' "${vhost_tmp}"
else
    if [[ -f "${VHOST_FILE}" ]] && ! cmp -s "${vhost_tmp}" "${VHOST_FILE}"; then
        cp -a "${VHOST_FILE}" "${VHOST_FILE}.bak.$(date +%Y%m%d%H%M%S)"
        log "Existing vhost differs: backup saved next to it."
    fi
    install -m 644 "${vhost_tmp}" "${VHOST_FILE}"
fi
rm -f "${vhost_tmp}"

run a2ensite "${SITE_NAME}"
run apache2ctl configtest
run systemctl enable apache2
# restart, not reload: the group membership of ${WEB_USER} and the new certificate are read at start.
run systemctl restart apache2

# --------------------------------------------------------------------------
step "Firewall"
# --------------------------------------------------------------------------
if (( SKIP_FIREWALL )); then
    log "Skipped (--skip-firewall)."
elif command -v ufw >/dev/null 2>&1 && ufw status 2>/dev/null | grep -q "Status: active"; then
    run ufw allow 443/tcp
else
    log "UFW is not active: nothing to open."
fi

# --------------------------------------------------------------------------
step "Test of the REST service"
# --------------------------------------------------------------------------
if (( DRY_RUN )); then
    log "[dry-run] would POST a login probe to https://localhost/login and expect HTTP 401."
else
    # An unknown user must give 401 "Invalid credentials": that proves TLS, Apache,
    # the WSGI application, the JWT key, the connection as uhdb_rest and the read
    # of the user table. A 500 means a database or secret problem.
    code="000"; body_file="$(mktemp)"
    for _ in 1 2 3 4 5 6; do
        code="$(curl -sS -m 20 --cacert "${CRT}" -o "${body_file}" -w '%{http_code}' \
                -H 'Content-Type: application/json' \
                -d '{"username":"__uh_probe__","password":"x"}' \
                https://localhost/login 2>/dev/null || true)"
        [[ "${code}" != "000" ]] && break
        sleep 2
    done
    case "${code}" in
        401) log "HTTP 401 from https://localhost/login -> OK (certificate, Apache, JWT key and database answer)." ;;
        500) warn "HTTP 500: Flask is running but cannot work. Check: sudo tail -n 40 ${ERROR_LOG}"
             warn "Usual causes: login uhdb_rest or its password, missing table scadmin_scuser, UHistLib or Config.py not readable by ${WEB_USER}." ;;
        000) warn "No answer on https://localhost/login (TLS or Apache). Check: sudo apache2ctl -S ; sudo tail -n 40 ${ERROR_LOG}" ;;
        *)   warn "Unexpected HTTP ${code}. Check: sudo tail -n 40 ${ERROR_LOG}" ;;
    esac
    rm -f "${body_file}"
fi

# --------------------------------------------------------------------------
cat <<EOF

==> Done.

    REST service    : https://${SERVER_NAME}/   (POST /login, then Bearer token)
    Certificate     : ${CRT}
    Fingerprint     : $( (( DRY_RUN )) && echo "(dry-run)" || openssl x509 -in "${CRT}" -noout -fingerprint -sha256 2>/dev/null | cut -d= -f2 )
    Apache error log: ${ERROR_LOG}
    Deployment log  : ${LOG_FILE}

    iPhone (DataView): copy ${CRT} to the phone, install the profile, then enable it under
    Settings > General > About > Certificate Trust Settings. The address used in the app
    must be one of the names of the certificate. Sign in with a uHistorian web account.
    After a code update:  sudo touch ${REST_DIR}/REST.wsgi
EOF
