#!/usr/bin/env bash
# ==============================================================================
# install-sqlserver-2025.sh
# Installs Microsoft SQL Server 2025 (GA, CU repository) on Ubuntu 24.04 LTS.
# Part of the uHistorian installation scripts.
#
# Modified by     Date         Comments
# M. Daigle       24DEC2026    Safe restart (lib/mssql.sh); SQL Server Agent enabled here.
#
# Usage:
#   sudo ./install-sqlserver-2025.sh [options]
#
# Options:
#   --edition <Developer|Express|Standard|Enterprise|Web|key>   (default: Developer)
#   --port <n>             TCP port (default: 1433)
#   --memory-mb <n>        Cap SQL Server memory (default: no cap)
#   --collation <name>     Server collation (default: SQL_Latin1_General_CP1_CI_AS)
#   --no-tools             Skip mssql-tools18 (sqlcmd) installation
#   --open-firewall        Open the TCP port in UFW (only if UFW is active)
#   --create-db <name>     Create an empty database after install (e.g. uHistorian)
#   -h, --help             Show this help
#
# Environment variables (optional, avoid interactive prompt):
#   MSSQL_SA_PASSWORD      Password for the 'sa' login
#
# Note: the edition "Developer" is free and NOT licensed for production use.
#       Use Express (free, production OK, 10 GB/db limit) or a paid edition
#       for production. Accepting the EULA is required: see
#       https://go.microsoft.com/fwlink/?LinkId=2214648 (and the SQL Server EULA).
# ==============================================================================

set -Eeuo pipefail

# ------------------------------- Defaults -------------------------------------
MSSQL_PID="${MSSQL_PID:-Developer}"
MSSQL_TCP_PORT="${MSSQL_TCP_PORT:-1433}"
MSSQL_MEMORY_LIMIT_MB="${MSSQL_MEMORY_LIMIT_MB:-}"
MSSQL_COLLATION="${MSSQL_COLLATION:-SQL_Latin1_General_CP1_CI_AS}"
INSTALL_TOOLS=1
OPEN_FIREWALL=0
CREATE_DB=""

MS_KEY_URL="https://packages.microsoft.com/keys/microsoft.asc"
MS_KEY_2025_URL="https://packages.microsoft.com/keys/microsoft-2025.asc"
MS_SERVER_LIST_URL="https://packages.microsoft.com/config/ubuntu/24.04/mssql-server-2025.list"
MS_PROD_LIST_URL="https://packages.microsoft.com/config/ubuntu/24.04/prod.list"

# ------------------------------- Helpers --------------------------------------
log()  { printf '\033[1;34m[INFO]\033[0m  %s\n' "$*"; }
warn() { printf '\033[1;33m[WARN]\033[0m  %s\n' "$*" >&2; }
err()  { printf '\033[1;31m[ERROR]\033[0m %s\n' "$*" >&2; }
die()  { err "$*"; exit 1; }

trap 'err "Failed at line ${LINENO} (exit code $?)."' ERR

usage() { sed -n '2,31p' "$0" | sed 's/^# \{0,1\}//'; }

# ------------------------------- Arguments ------------------------------------
while [[ $# -gt 0 ]]; do
    case "$1" in
        --edition)       MSSQL_PID="${2:?missing value}"; shift 2 ;;
        --port)          MSSQL_TCP_PORT="${2:?missing value}"; shift 2 ;;
        --memory-mb)     MSSQL_MEMORY_LIMIT_MB="${2:?missing value}"; shift 2 ;;
        --collation)     MSSQL_COLLATION="${2:?missing value}"; shift 2 ;;
        --no-tools)      INSTALL_TOOLS=0; shift ;;
        --open-firewall) OPEN_FIREWALL=1; shift ;;
        --create-db)     CREATE_DB="${2:?missing value}"; shift 2 ;;
        -h|--help)       usage; exit 0 ;;
        *)               die "Unknown option: $1 (use --help)" ;;
    esac
done

# shellcheck source=lib/mssql.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/mssql.sh"

# ------------------------------- Pre-checks -----------------------------------
[[ $EUID -eq 0 ]] || die "Run this script as root (sudo $0)."

# shellcheck disable=SC1091
source /etc/os-release
[[ "${ID:-}" == "ubuntu" && "${VERSION_ID:-}" == "24.04" ]] \
    || die "This script targets Ubuntu 24.04 (detected: ${PRETTY_NAME:-unknown})."

[[ "$(uname -m)" == "x86_64" ]] \
    || die "SQL Server on Linux requires x86_64 (detected: $(uname -m))."

mem_mb=$(awk '/MemTotal/ {printf "%d", $2/1024}' /proc/meminfo)
if (( mem_mb < 2000 )); then
    die "SQL Server needs at least 2 GB of RAM (detected: ${mem_mb} MB)."
fi

[[ "$MSSQL_TCP_PORT" =~ ^[0-9]+$ ]] && (( MSSQL_TCP_PORT >= 1 && MSSQL_TCP_PORT <= 65535 )) \
    || die "Invalid port: $MSSQL_TCP_PORT"

if [[ -n "$MSSQL_MEMORY_LIMIT_MB" ]]; then
    [[ "$MSSQL_MEMORY_LIMIT_MB" =~ ^[0-9]+$ ]] && (( MSSQL_MEMORY_LIMIT_MB >= 2000 )) \
        || die "--memory-mb must be an integer >= 2000."
fi

if [[ -n "$CREATE_DB" && ! "$CREATE_DB" =~ ^[A-Za-z_][A-Za-z0-9_]{0,127}$ ]]; then
    die "Invalid database name: $CREATE_DB"
fi

# --------------------------- SA password handling -----------------------------
# Complexity rule: >= 8 chars, with 3 of 4 categories (upper, lower, digit, symbol).
check_password() {
    local p="$1" c=0
    (( ${#p} >= 8 )) || return 1
    [[ "$p" =~ [A-Z] ]]        && c=$((c+1))
    [[ "$p" =~ [a-z] ]]        && c=$((c+1))
    [[ "$p" =~ [0-9] ]]        && c=$((c+1))
    [[ "$p" =~ [^A-Za-z0-9] ]] && c=$((c+1))
    (( c >= 3 ))
}

already_installed=0
dpkg -s mssql-server >/dev/null 2>&1 && already_installed=1

if (( already_installed == 0 )); then
    if [[ -z "${MSSQL_SA_PASSWORD:-}" ]]; then
        [[ -t 0 ]] || die "No TTY and MSSQL_SA_PASSWORD is not set."
        while true; do
            read -r -s -p "Enter SA password (min 8 chars, 3 of: upper/lower/digit/symbol): " pw1; echo
            read -r -s -p "Confirm SA password: " pw2; echo
            [[ "$pw1" == "$pw2" ]] || { warn "Passwords do not match."; continue; }
            check_password "$pw1" || { warn "Password does not meet complexity requirements."; continue; }
            MSSQL_SA_PASSWORD="$pw1"
            break
        done
    else
        check_password "$MSSQL_SA_PASSWORD" || die "MSSQL_SA_PASSWORD does not meet complexity requirements."
    fi
    export MSSQL_SA_PASSWORD
fi

# ------------------------------- Repositories ---------------------------------
log "Installing prerequisites..."
export DEBIAN_FRONTEND=noninteractive
# Drop a possibly broken repo file from a previous failed run, so apt-get update works.
rm -f /etc/apt/sources.list.d/mssql-server-2025.list
apt-get update -y
apt-get install -y --no-install-recommends curl ca-certificates gnupg

# Microsoft's .list files may reference a keyring through "signed-by=<path>"
# (e.g. /usr/share/keyrings/microsoft-prod.gpg). In that case apt ignores
# /etc/apt/trusted.gpg.d, so the key must be installed at exactly that path.
log "Configuring SQL Server 2025 repository (CU channel)..."
curl -fsSL "$MS_SERVER_LIST_URL" -o /etc/apt/sources.list.d/mssql-server-2025.list

log "Importing Microsoft GPG keys (legacy + 2025)..."
tmpkeys="$(mktemp -d)"
curl -fsSL "$MS_KEY_URL"      -o "$tmpkeys/microsoft.asc"
curl -fsSL "$MS_KEY_2025_URL" -o "$tmpkeys/microsoft-2025.asc"
install -d -m 755 /usr/share/keyrings
gpg --batch --yes --dearmor -o /usr/share/keyrings/microsoft-prod.gpg "$tmpkeys/microsoft.asc"
# Append the 2025 key (concatenated binary keyrings are valid).
gpg --batch --dearmor < "$tmpkeys/microsoft-2025.asc" >> /usr/share/keyrings/microsoft-prod.gpg
chmod 644 /usr/share/keyrings/microsoft-prod.gpg
# Also keep keys in trusted.gpg.d for list files without signed-by.
install -m 644 "$tmpkeys/microsoft.asc"      /etc/apt/trusted.gpg.d/microsoft.asc
install -m 644 "$tmpkeys/microsoft-2025.asc" /etc/apt/trusted.gpg.d/microsoft-2025.asc

# If the list names a different keyring path, install the keys there too.
keyring_path="$(grep -oP 'signed-by=\K[^] ]+' /etc/apt/sources.list.d/mssql-server-2025.list | head -n1 || true)"
if [[ -n "$keyring_path" && "$keyring_path" != "/usr/share/keyrings/microsoft-prod.gpg" ]]; then
    log "Repository expects keyring at $keyring_path"
    install -d -m 755 "$(dirname "$keyring_path")"
    install -m 644 /usr/share/keyrings/microsoft-prod.gpg "$keyring_path"
fi
rm -rf "$tmpkeys"

# Remove the obsolete preview repository if present (pre-release builds).
if [[ -f /etc/apt/sources.list.d/mssql-server-preview.list ]]; then
    warn "Removing obsolete mssql-server-preview repository."
    rm -f /etc/apt/sources.list.d/mssql-server-preview.list
fi

apt-get update -y

# ------------------------------- Install --------------------------------------
if (( already_installed )); then
    log "mssql-server is already installed: upgrading package only, skipping setup."
    apt-get install -y --only-upgrade mssql-server || true
else
    log "Installing mssql-server..."
    apt-get install -y mssql-server

    log "Running initial SQL Server setup (edition: ${MSSQL_PID})..."
    # Password is passed through the environment, never on the command line.
    MSSQL_PID="$MSSQL_PID" ACCEPT_EULA=Y /opt/mssql/bin/mssql-conf -n setup accept-eula
fi

# ------------------------------- Configuration --------------------------------
log "Applying configuration (port ${MSSQL_TCP_PORT})..."
/opt/mssql/bin/mssql-conf set network.tcpport "$MSSQL_TCP_PORT" >/dev/null
# SQL Server Agent runs the nightly backup. Set here so that one restart is enough.
/opt/mssql/bin/mssql-conf set sqlagent.enabled true >/dev/null

if [[ -n "$MSSQL_MEMORY_LIMIT_MB" ]]; then
    log "Limiting memory to ${MSSQL_MEMORY_LIMIT_MB} MB..."
    /opt/mssql/bin/mssql-conf set memory.memorylimitmb "$MSSQL_MEMORY_LIMIT_MB"
fi

# Collation can only be changed offline and only before user data exists.
if (( already_installed == 0 )) && [[ "$MSSQL_COLLATION" != "SQL_Latin1_General_CP1_CI_AS" ]]; then
    log "Setting server collation to ${MSSQL_COLLATION}..."
    mssql_wait_ready 180 || true
    mssql_stop 60 || die "SQL Server does not stop. Check: journalctl -u mssql-server"
    # set-collation prompts for the collation on stdin.
    MSSQL_SA_PASSWORD="$MSSQL_SA_PASSWORD" /opt/mssql/bin/mssql-conf set-collation <<<"$MSSQL_COLLATION"
fi

systemctl enable mssql-server >/dev/null 2>&1 || true
log "Restarting SQL Server (up to a few minutes)..."
mssql_restart || die "SQL Server did not restart. Check: journalctl -u mssql-server and /var/opt/mssql/log/errorlog"

# ------------------------------- Client tools ---------------------------------
if (( INSTALL_TOOLS )); then
    log "Installing mssql-tools18 (sqlcmd) and unixODBC..."
    curl -fsSL "$MS_PROD_LIST_URL" -o /etc/apt/sources.list.d/mssql-release.list
    apt-get update -y
    ACCEPT_EULA=Y apt-get install -y mssql-tools18 unixodbc-dev

    profile=/etc/profile.d/mssql-tools.sh
    echo 'export PATH="$PATH:/opt/mssql-tools18/bin"' > "$profile"
    chmod 644 "$profile"
    export PATH="$PATH:/opt/mssql-tools18/bin"
fi

# ------------------------------- Firewall -------------------------------------
if (( OPEN_FIREWALL )); then
    if command -v ufw >/dev/null 2>&1 && ufw status | grep -q "Status: active"; then
        log "Opening TCP ${MSSQL_TCP_PORT} in UFW..."
        ufw allow "${MSSQL_TCP_PORT}/tcp"
    else
        warn "UFW is not active: nothing to do for the firewall."
    fi
fi

# ------------------------------- Optional DB ----------------------------------
if [[ -n "$CREATE_DB" ]]; then
    if (( INSTALL_TOOLS == 0 )) && ! command -v sqlcmd >/dev/null 2>&1; then
        warn "sqlcmd unavailable: skipping database creation."
    elif [[ -z "${MSSQL_SA_PASSWORD:-}" ]]; then
        warn "SA password unknown (existing install): skipping database creation."
    else
        log "Creating database [${CREATE_DB}]..."
        # SQLCMDPASSWORD keeps the password out of the process list.
        SQLCMDPASSWORD="$MSSQL_SA_PASSWORD" /opt/mssql-tools18/bin/sqlcmd \
            -S "localhost,${MSSQL_TCP_PORT}" -U sa -C -b \
            -Q "IF DB_ID(N'${CREATE_DB}') IS NULL CREATE DATABASE [${CREATE_DB}];"
    fi
fi

# ------------------------------- Summary --------------------------------------
version="$(/opt/mssql/bin/sqlservr --version 2>/dev/null | head -n1 || true)"
echo
log "SQL Server 2025 installation complete."
echo "  Service : $(systemctl is-active mssql-server)  (systemctl status mssql-server)"
echo "  Version : ${version:-n/a}"
echo "  Edition : ${MSSQL_PID}"
echo "  Port    : ${MSSQL_TCP_PORT}"
echo "  Logs    : /var/opt/mssql/log/errorlog  |  journalctl -u mssql-server"
if (( INSTALL_TOOLS )); then
    echo "  Test    : sqlcmd -S localhost,${MSSQL_TCP_PORT} -U sa -C   (open a new shell for PATH)"
fi
