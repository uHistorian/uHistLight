#!/usr/bin/env bash
#
# install.sh - uHistorian installer: from a fresh Ubuntu 24.04 to a running system.
#
# Seven stages, in this order. Each stage that finishes is remembered
# (/var/lib/uhistorian/install.state): after a problem, fix the cause and run
# the installer again, it continues where it stopped.
#
#   1  Pre-check of the computer (changes nothing)
#   2  Copy of the kit to /UHist
#   3  SQL Server 2025 (and SQL Server Agent)
#   4  Database UHIST, SQL accounts, generated passwords
#   5  Python environment and the uh* services
#   6  Web site, REST service (HTTPS certificate) and first administrator
#   7  Validation and start of the system
#
# Every password is generated and saved under /etc/uhistorian (root only).
# The installer asks for the web administrator only, and never prints a password.
#
# Modified by     Date         Comments
# M. Daigle       23DEC2026    First version.
# M. Daigle       24DEC2026    Install curl if missing; safe SQL Server restart; resume a half-installed SQL Server;
#                              create DATA/SQLBackup for the nightly backup.
# M. Daigle       26DEC2026    One line per stage on the screen, details in the log; --verbose.
# M. Daigle       29DEC2026    Record the database updates; install the command uh-update.
#
# Usage:
#   sudo ./install.sh [options]        install (or resume)
#   sudo ./install.sh check            run only the pre-check
#   sudo ./install.sh validate         check an installed system
#
# Options:
#   --resume                 Accepted for clarity: an unfinished installation is always resumed
#   --dry-run                Show the stages and run the pre-check only
#   --verbose                Show every message (they are always in the log)
#   --yes                    Do not ask for the final confirmation
#   --admin-user NAME        Web administrator (else asked; or UHIST_ADMIN_USER)
#                            The password is asked, or taken from UHIST_ADMIN_PASSWORD
#   --public-host NAME       Public name (DDNS) written in the certificate and in the
#                            allowed host names (or UHIST_PUBLIC_HOST)
#   --edition NAME           SQL Server edition: Developer (default), Express, Standard...
#   --reset-db               Delete a database UHIST left by a FAILED attempt of this installer
#   --reset-state            Forget which stages are finished (installs nothing, deletes nothing)
#   -h, --help               This help

set -Eeuo pipefail

INSTALL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KIT_ROOT="$(cd "${INSTALL_DIR}/../.." && pwd)"
# shellcheck source=lib/common.sh
source "${INSTALL_DIR}/lib/common.sh"
# shellcheck source=lib/mssql.sh
source "${INSTALL_DIR}/lib/mssql.sh"
# shellcheck source=lib/progress.sh
source "${INSTALL_DIR}/lib/progress.sh"
# shellcheck source=lib/dbupdate.sh
source "${INSTALL_DIR}/lib/dbupdate.sh"

TARGET_INSTALL="${UH_ROOT}/ETC/Install"   # the copy in /UHist is the one that runs the stages 3 to 7

CMD="install"; DRY_RUN=0; ASSUME_YES=0; RESET_DB=0; RESET_STATE=0; VERBOSE=0
ADMIN_USER="${UHIST_ADMIN_USER:-}"
ADMIN_PASS="${UHIST_ADMIN_PASSWORD:-}"
PUBLIC_HOST="${UHIST_PUBLIC_HOST:-}"
EDITION=""
unset UHIST_ADMIN_PASSWORD   # not passed to anything but the stage that needs it

STAGE_NAMES=("" "Pre-check of the computer" "Copy of the kit to ${UH_ROOT}" "SQL Server 2025"
             "Database UHIST" "Python environment and services" "Web site and REST service"
             "Validation and start")

STAGE_FUNCS=("" s1_check s2_copy s3_sqlserver s4_database s5_services s6_web s7_validate)

while (( $# )); do
    case "$1" in
        check|validate) CMD="$1"; shift ;;
        --resume)       shift ;;
        --dry-run)      DRY_RUN=1; shift ;;
        --yes|-y)       ASSUME_YES=1; shift ;;
        --admin-user)   ADMIN_USER="${2:?missing value for --admin-user}"; shift 2 ;;
        --public-host)  PUBLIC_HOST="${2:?missing value for --public-host}"; shift 2 ;;
        --edition)      EDITION="${2:?missing value for --edition}"; shift 2 ;;
        --reset-db)     RESET_DB=1; shift ;;
        --verbose)      VERBOSE=1; shift ;;
        --reset-state)  RESET_STATE=1; shift ;;
        -h|--help)      sed -n '2,/^set -E/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "Unknown option: $1 (use --help)" ;;
    esac
done

[[ ${EUID} -eq 0 ]] || die "Run the installer with sudo:  sudo ./install.sh"

case "${CMD}" in
    check)    exec "${INSTALL_DIR}/01-check.sh" ;;
    validate) exec "${INSTALL_DIR}/06-validate.sh" ;;
esac

if (( RESET_STATE )); then
    rm -f "${UH_STATE_FILE}"
    echo "The list of finished stages was erased. Nothing else was changed."
    exit 0
fi

# Only one installer at a time.
install -d -m 755 /var/lock 2>/dev/null || true
exec 9>"${UH_STATE_DIR%/}.lock"
flock -n 9 || die "Another installation is running."

log_start

VERSION="$(cat "${KIT_ROOT}/VERSION" 2>/dev/null || echo "development")"
printf '\nuHistorian installer, version %s\n' "${VERSION}"

# --------------------------------------------------------------------------
if (( DRY_RUN )); then
    echo
    echo "DRY RUN: the stages below would run, in this order. Only the pre-check is executed."
    for n in 1 2 3 4 5 6 7; do
        mark="to do"; state_done "s${n}" && mark="finished"
        printf '  Stage %d of 7  %-36s %s\n' "${n}" "${STAGE_NAMES[$n]}" "${mark}"
    done
    echo
    "${INSTALL_DIR}/01-check.sh"
    exit $?
fi

# --------------------------------------------------------------------------
# Questions (only if the web stage is still to do), asked once, before anything is changed
# --------------------------------------------------------------------------
ask_inputs() {
    state_done s6 && return 0
    if [[ -z "${ADMIN_USER}" || -z "${ADMIN_PASS}" ]]; then
        echo
        echo "A few questions, then the installation runs without you."
    fi
    if [[ -z "${ADMIN_USER}" ]]; then
        [[ -t 0 ]] || die "No terminal: give --admin-user and UHIST_ADMIN_PASSWORD."
        while :; do
            read -r -p "  Name of the web site administrator: " ADMIN_USER
            [[ "${ADMIN_USER}" =~ ^[A-Za-z0-9_.@+-]+$ ]] && break
            warn "Use letters, digits and _ . @ + - only."
        done
    fi
    [[ "${ADMIN_USER}" =~ ^[A-Za-z0-9_.@+-]+$ ]] || die "Invalid administrator name: ${ADMIN_USER}"
    if [[ -z "${ADMIN_PASS}" ]]; then
        [[ -t 0 ]] || die "No terminal: set UHIST_ADMIN_PASSWORD."
        local p2
        while :; do
            read -r -s -p "  Password of ${ADMIN_USER} (8 characters or more): " ADMIN_PASS; echo
            read -r -s -p "  Type it again: " p2; echo
            if [[ ${#ADMIN_PASS} -lt 8 ]]; then warn "At least 8 characters."; continue; fi
            [[ "${ADMIN_PASS}" == "${p2}" ]] && break
            warn "The two passwords differ."
        done
    fi
    if [[ -z "${PUBLIC_HOST}" && -t 0 && ${ASSUME_YES} -eq 0 ]]; then
        read -r -p "  Public host name for access from outside (Enter to skip): " PUBLIC_HOST
    fi
    if [[ -n "${PUBLIC_HOST}" && ! "${PUBLIC_HOST}" =~ ^[A-Za-z0-9]([A-Za-z0-9.-]{0,251})$ ]]; then
        die "Invalid public host name: ${PUBLIC_HOST}"
    fi
}

# --------------------------------------------------------------------------
# Stages (each one runs in its own shell and stops at the first error)
# --------------------------------------------------------------------------
s1_check() {
    # A minimal Ubuntu has no curl, which the Internet test and later stages need.
    if ! command -v curl >/dev/null 2>&1 || [[ ! -s /etc/ssl/certs/ca-certificates.crt ]]; then
        info "Installing curl and ca-certificates (needed by the installer)"
        apt-get update -qq || true
        DEBIAN_FRONTEND=noninteractive apt-get install -y -qq curl ca-certificates \
            || die "Cannot install curl. Check the Internet access of this computer, then run the installer again."
    fi
    "${INSTALL_DIR}/01-check.sh" || die "The pre-check found a problem (see the FAIL lines above). Fix it, then run the installer again."
}

s2_copy() {
    if [[ "$(realpath "${KIT_ROOT}")" == "$(realpath -m "${UH_ROOT}")" ]]; then
        echo "The kit is already in ${UH_ROOT}: nothing to copy."
    else
        if [[ -d "${UH_ROOT}/BIN/Main" && ! -f "${UH_STATE_FILE}" ]]; then
            die "${UH_ROOT} already holds a system. This installer only creates new systems: use the update tool."
        fi
        install -d -m 755 "${UH_ROOT}"
        # Everything but version-control data, caches, virtual environments, and the certificate and
        # vhost of another server (the certificate is generated here, the vhost is written by the installer).
        tar -C "${KIT_ROOT}" \
            --exclude=.git --exclude=.gitignore --exclude='__pycache__' --exclude='*.pyc' \
            --exclude=venv --exclude=./install.sh --exclude=./update.sh \
            --exclude=WEB/FLASK/REST/uhistorian.crt --exclude=WEB/FLASK/REST/uhistorian-ssl.conf \
            -cf - . | tar -C "${UH_ROOT}" -xf -
    fi
    install -d -m 755 "${UH_ROOT}/DATA" "${UH_ROOT}/LOG"
    [[ -f "${TARGET_INSTALL}/install.sh" ]] || die "The copy is incomplete: ${TARGET_INSTALL}/install.sh is missing."
    find "${TARGET_INSTALL}" -type f \( -name '*.sh' -o -name 'uhist-iface-service' \) -exec chmod u+x {} +
}

enable_sql_agent() {
    local conf=/var/opt/mssql/mssql.conf
    if ! sed -n '/^\[sqlagent\]/,/^\[/p' "${conf}" 2>/dev/null | grep -qiE '^[[:space:]]*enabled[[:space:]]*=[[:space:]]*true'; then
        info "Enabling SQL Server Agent (nightly backup)"
        /opt/mssql/bin/mssql-conf set sqlagent.enabled true
        mssql_restart || die "SQL Server did not restart. See: sudo journalctl -u mssql-server -n 30"
    fi
}

s3_sqlserver() {
    local sa_file="${UH_SECRETS}/sys/sa" pw
    install -d -m 755 -o root -g root "${UH_SECRETS}"
    install -d -m 700 -o root -g root "${UH_SECRETS}/sys"
    if pkg_installed mssql-server; then
        [[ -s "${sa_file}" ]] || die "SQL Server is installed, but its administrator password ('sa') is not saved in ${sa_file}. \
This installer only works with a SQL Server it installed itself."
        echo "SQL Server is already installed."
        # An attempt stopped half-way leaves the engine without its tools: finish it.
        [[ -x "${SQLCMD}" ]] || "${TARGET_INSTALL}/install-sqlserver-2025.sh"
    else
        pw="$(gen_password 24)"
        ( umask 077; printf '%s' "${pw}" > "${sa_file}" )
        chown root:root "${sa_file}"; chmod 600 "${sa_file}"
        local args=()
        [[ -n "${EDITION}" ]] && args+=(--edition "${EDITION}")
        MSSQL_SA_PASSWORD="${pw}" "${TARGET_INSTALL}/install-sqlserver-2025.sh" "${args[@]}"
        unset pw
    fi
    [[ -z "${UH_TEST:-}" ]] && enable_sql_agent
    local one
    one="$(SQLCMDPASSWORD="$(cat "${sa_file}")" "${SQLCMD}" -S localhost -U sa -C -h -1 -W -b -Q 'SET NOCOUNT ON; SELECT 1' 2>/dev/null | head -n1 | tr -d '[:space:]')"
    [[ "${one}" == "1" ]] || die "Cannot connect to SQL Server as 'sa'. See: sudo journalctl -u mssql-server -n 30"
}

sql_sa() { SQLCMDPASSWORD="$(cat "${UH_SECRETS}/sys/sa")" "${SQLCMD}" -S localhost -U sa -C -h -1 -W -b "$@"; }

reset_database() {  # confirmed by confirm_reset_db
    sql_sa -Q "IF DB_ID(N'UHIST') IS NOT NULL BEGIN ALTER DATABASE [UHIST] SET SINGLE_USER WITH ROLLBACK IMMEDIATE; DROP DATABASE [UHIST]; END;
IF EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = N'SC_Database_Maintenance') EXEC msdb.dbo.sp_delete_job @job_name = N'SC_Database_Maintenance';
IF EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'uhdb_admin')   DROP LOGIN [uhdb_admin];
IF EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'uhdb_web')     DROP LOGIN [uhdb_web];
IF EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'uhdb_rest')    DROP LOGIN [uhdb_rest];
IF EXISTS (SELECT 1 FROM sys.server_principals WHERE name = N'uhdb_service') DROP LOGIN [uhdb_service];"
    rm -f "${UH_SECRETS}"/sql/uhdb_* "${UH_SECRETS}"/web/uhdb_web "${UH_SECRETS}"/web/django_secret_key
    echo "Leftovers deleted."
}

s4_database() {
    local n
    n="$(sql_sa -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.databases WHERE name = N'UHIST'" | head -n1 | tr -d '[:space:]')"
    if [[ "${n}" != "0" ]]; then
        if (( RESET_DB )); then reset_database
        else die "A database named UHIST already exists, and this installer did not finish creating it. \
If it is a leftover of a failed attempt, run:  sudo ./install.sh --reset-db"; fi
    fi
    # The group that reads the web, REST and service passwords exists before the secrets are written
    # (deploy.sh checks it; Apache, which would create www-data, is installed later).
    getent group uhsecrets >/dev/null || groupadd --system uhsecrets
    UHIST_WEB_GROUP=uhsecrets \
    SQLCMDPASSWORD="$(cat "${UH_SECRETS}/sys/sa")" \
    UHDB_ADMIN_PWD="$(gen_password 24)" UHDB_WEB_PWD="$(gen_password 24)" \
    UHDB_REST_PWD="$(gen_password 24)"  UHDB_SERVICE_PWD="$(gen_password 24)" \
        "${TARGET_INSTALL}/uhist-db-deploy/deploy.sh" -S localhost -U sa -C
    # The new schema already holds every database update: record them for update.sh.
    db_updates_mark_all "${TARGET_INSTALL}/uhist-db-deploy/updates"
}

s5_services() {
    "${TARGET_INSTALL}/uhist-deploy/deploy_uhist.sh" --no-start
    # Procedure YY_DB_BACKUP (nightly job) writes here, with the account of SQL Server.
    if id mssql >/dev/null 2>&1; then
        install -d -m 750 -o mssql -g mssql "${UH_ROOT}/DATA/SQLBackup"
        runuser -u mssql -- test -w "${UH_ROOT}/DATA/SQLBackup" \
            || die "SQL Server cannot write its backups in ${UH_ROOT}/DATA/SQLBackup (check the permissions of ${UH_ROOT} and ${UH_ROOT}/DATA)."
    fi
}

s6_web() {
    local name ip alias allowed args=() rest_args=()
    name="$(hostname -s)"
    ip="$(hostname -I | awk '{print $1}')"
    alias="${ip}"; allowed="${name},${ip},localhost,127.0.0.1"
    if [[ -n "${PUBLIC_HOST}" ]]; then alias+=" ${PUBLIC_HOST}"; allowed+=",${PUBLIC_HOST}"; fi
    args=(--server-name "${name}" --server-alias "${alias}" --allowed-hosts "${allowed}" --admin-user "${ADMIN_USER}")
    # Older versions of the database deployment saved the web password in web/ instead of sql/.
    if [[ ! -s "${UH_SECRETS}/sql/uhdb_web" && -s "${UH_SECRETS}/web/uhdb_web" ]]; then
        args+=(--db-password-file "${UH_SECRETS}/web/uhdb_web")
    fi
    UHIST_ADMIN_PASSWORD="${ADMIN_PASS}" "${TARGET_INSTALL}/uhist-web-deploy/deploy_uhistorian_web.sh" "${args[@]}" \
        || die "The web deployment failed. If the message mentions the administrator password, it was refused: use 8 characters or more, not a common word, not only digits."
    "${TARGET_INSTALL}/SystemFiles/install_systemfiles.sh"
    install -m 755 "${TARGET_INSTALL}/uh-update" /usr/local/sbin/uh-update
    rest_args=(--server-name "${name}")
    [[ -n "${PUBLIC_HOST}" ]] && rest_args+=(--alt "${PUBLIC_HOST}")
    "${TARGET_INSTALL}/uhist-web-deploy/deploy_rest.sh" "${rest_args[@]}"
    if command -v ufw >/dev/null 2>&1 && ufw status 2>/dev/null | grep -q "Status: active"; then ufw allow 80/tcp; fi
}

s7_validate() {
    "${TARGET_INSTALL}/06-validate.sh" --start
}

confirm_reset_db() {
    state_done s4 && die "The database was created by a finished installation and is in use: it is not deleted."
    echo "The database UHIST and the accounts uhdb_* left by the failed attempt will be DELETED, if they exist."
    local answer
    [[ -t 0 ]] || die "--reset-db needs a terminal for its confirmation."
    read -r -p "Type DELETE to confirm: " answer
    [[ "${answer}" == "DELETE" ]] || die "Cancelled."
}

# --------------------------------------------------------------------------
# Run
# --------------------------------------------------------------------------
if [[ -f "${UH_STATE_FILE}" ]] && ! state_done s7; then
    echo "An unfinished installation was found: the finished stages are skipped."
fi
(( RESET_DB )) && confirm_reset_db
ask_inputs

if (( ! ASSUME_YES )) && [[ -t 0 ]] && ! state_done s7; then
    echo
    echo "The installer will now install SQL Server, the uHistorian database, the services, the web site"
    echo "and the REST service on this computer ($(hostname -s)). It takes about 5 minutes,"
    echo "or more if the Internet connection is slow."
    read -r -p "Continue? [y/N] " go
    [[ "${go}" =~ ^[YyOo]$ ]] || { echo "Cancelled. Nothing was changed."; exit 0; }
fi

log_end_copy          # from here, only say() and the stages write to the log
export DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l
echo
(( VERBOSE )) || echo "Details: ${UH_LOG}"
echo
for n in 1 2 3 4 5 6 7; do
    if state_done "s${n}"; then
        say "$(printf '  [ -- ] %d/7  %-32s already done' "${n}" "${STAGE_NAMES[$n]}")"
        continue
    fi
    run_stage "${n}" "${STAGE_NAMES[$n]}" "${STAGE_FUNCS[${n}]}"
    if (( STAGE_RC != 0 )); then
        echo
        echo "The installation stopped. Fix the cause shown above, then continue with:"
        echo "  sudo ${UH_ROOT}/ETC/Install/install.sh"
        echo "Full log: ${UH_LOG}  (send it when you ask for help)"
        exit 1
    fi
    state_mark "s${n}"
    [[ "${n}" == "6" ]] && ADMIN_PASS=""
done

ip="$(hostname -I | awk '{print $1}')"
cat <<EOF

${C_GRN}uHistorian is installed and running.${C_OFF}

  Web site      : http://${ip}/        (sign in as ${ADMIN_USER:-the administrator you created})
  REST service  : https://${ip}/       (DataView iPhone app)
  Certificate   : /etc/ssl/uhistorian/uhistorian.crt   (copy this file to the iPhone)
  Passwords     : /etc/uhistorian   (root only; never send them by e-mail)
  Log           : ${UH_LOG}
  Check again   : sudo ${TARGET_INSTALL}/install.sh validate
EOF
