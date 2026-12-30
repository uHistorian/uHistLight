#!/usr/bin/env bash
#
# install_systemfiles.sh
#
# Installs the root-owned helper files that the Parameters page of the web site
# needs to manage the uHistorian interfaces and services:
#
#   uhist-iface-service        -> /usr/local/sbin/uhist-iface-service       (root:root 755)
#   uhist-interfaces.sudoers   -> /etc/sudoers.d/uhist-interfaces           (root:root 440, checked with visudo)
#   uhist-services.list        -> /etc/uhistorian/services/                 (root:root 644)
#   *.service.in               -> /etc/uhistorian/services/                 (root:root 644)
#
# These files run as root or decide what the web user may control: they are
# copied OUT of /UHist (whose files belong to the service account or to the
# web user) and stay owned by root. Run this script again after an update.
#
# Modified by     Date         Comments
# M. Daigle       23DEC2026    First version.
#
# Usage:  sudo ./install_systemfiles.sh [--web-user USER] [--dry-run]
#   --web-user USER   Account that runs Django (default: www-data); written in the sudoers file
#   --dry-run         Show what would be installed, change nothing

set -Eeuo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WEB_USER="www-data"
SBIN_DIR="${UH_SBIN_DIR:-/usr/local/sbin}"
SUDOERS_DIR="${UH_SUDOERS_DIR:-/etc/sudoers.d}"
MODELS_DIR="${UH_MODELS_DIR:-/etc/uhistorian/services}"
DRY=0

die()  { echo "ERROR: $*" >&2; exit 1; }
log()  { echo "    $*"; }

while (( $# )); do
    case "$1" in
        --web-user) WEB_USER="${2:?missing value for --web-user}"; shift 2 ;;
        --dry-run)  DRY=1; shift ;;
        -h|--help)  sed -n '2,/^set -E/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "Unknown option: $1" ;;
    esac
done

[[ "${WEB_USER}" =~ ^[a-z_][a-z0-9_-]*$ ]] || die "Invalid --web-user: ${WEB_USER}"
(( DRY )) || [[ ${EUID} -eq 0 ]] || die "Run as root (sudo)."

# install_if_changed <source file> <target> <mode>
install_if_changed() {
    local src="$1" dst="$2" mode="$3"
    [[ -f "${src}" ]] || die "${src} not found."
    if [[ -f "${dst}" ]] && cmp -s "${src}" "${dst}"; then
        log "${dst}: up to date"
        return 0
    fi
    if (( DRY )); then log "[dry-run] install ${src} -> ${dst} (${mode})"; return 0; fi
    install -D -o root -g root -m "${mode}" "${src}" "${dst}"
    log "${dst}: installed"
}

echo "==> Helper scripts and models"
(( DRY )) || install -d -o root -g root -m 755 "${MODELS_DIR}"
install_if_changed "${SRC}/uhist-iface-service"   "${SBIN_DIR}/uhist-iface-service" 755
install_if_changed "${SRC}/uhist-services.list"   "${MODELS_DIR}/uhist-services.list" 644
shopt -s nullglob
models=("${SRC}"/*.service.in)
(( ${#models[@]} )) || die "No *.service.in model found in ${SRC}."
for m in "${models[@]}"; do
    install_if_changed "${m}" "${MODELS_DIR}/$(basename "${m}")" 644
done

echo "==> sudo rule for the web user (${WEB_USER})"
tmp="$(mktemp)"; trap 'rm -f "${tmp}"' EXIT
# The model names www-data; replace it by the real web user.
sed "s/^www-data /${WEB_USER} /" "${SRC}/uhist-interfaces.sudoers" > "${tmp}"
grep -q "^${WEB_USER} ALL=(root) NOPASSWD: ${SBIN_DIR}/uhist-iface-service\$" "${tmp}" \
    || grep -q "^${WEB_USER} ALL=(root) NOPASSWD: /usr/local/sbin/uhist-iface-service\$" "${tmp}" \
    || die "The sudoers model has no rule for ${WEB_USER}."
if command -v visudo >/dev/null 2>&1; then
    visudo -cf "${tmp}" >/dev/null || die "The sudoers file is not valid: nothing was installed."
else
    (( DRY )) || die "visudo not found (install the sudo package)."
fi
install_if_changed "${tmp}" "${SUDOERS_DIR}/uhist-interfaces" 440
if (( ! DRY )) && command -v visudo >/dev/null 2>&1; then
    visudo -c >/dev/null || die "visudo reports an error after the installation: check ${SUDOERS_DIR}/uhist-interfaces."
fi
echo "==> Done."
