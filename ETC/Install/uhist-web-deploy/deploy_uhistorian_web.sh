#!/usr/bin/env bash
#
# deploy_uhistorian_web.sh
#
# Deploys the uHistorian Django web application on a NEW Ubuntu 24.04 server:
#   1. system packages (Python 3.12, unixODBC, Apache, mod_wsgi)
#   2. Microsoft ODBC Driver 18 for SQL Server
#   3. virtual environment in <base>/venv, built from the requirements lock file
#   4. secrets under /etc/uhistorian: sql/<login> (SQL password) and web/django_secret_key,
#      group "uhsecrets" (mode 640), www-data added to that group
#   5. file permissions, Django checks, collectstatic
#   6. Apache virtual host "uhistorian" (mod_wsgi daemon mode)
#
# The script is idempotent: it can be run again after a code update.
# Migrations: the database schema is created by the database deployment. On a first deployment the
# script only RECORDS the Django migrations as applied ("migrate --fake") after checking that every
# model table exists. Real schema migrations are never applied (the uhdb_web login has no DDL rights).
#
# Usage:  sudo ./deploy_uhistorian_web.sh [options]      (see --help)

set -Eeuo pipefail
trap 'rc=$?; echo "ERROR: command failed at line ${LINENO} (exit ${rc}). See ${LOG_FILE:-the output above}." >&2' ERR

# --------------------------------------------------------------------------
# Defaults (override with options or environment variables)
# --------------------------------------------------------------------------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_DIR="${UHIST_BASE_DIR:-/UHist/WEB}"
REQ_FILE=""
SECRETS_DIR="${UHIST_SECRETS_DIR:-/etc/uhistorian}"
STATIC_ROOT="/var/www/uhistorian/static"   # replaced by the value found in settings.py
STATIC_URL="/static/"                      # idem
SITE_NAME="uhistorian"
SERVER_NAME="$(hostname -s)"
SERVER_ALIAS="$(hostname -I 2>/dev/null | awk '{print $1}' || true)"
WSGI_PROCESSES=2
WSGI_THREADS=15
PYTHON_BIN="/usr/bin/python3.12"
WEB_USER="www-data"
SECRETS_GROUP="uhsecrets"
ALLOWED_HOSTS_VALUE=""
ENVVARS_FILE="/etc/apache2/envvars"
DB_LOGIN="uhdb_web"
DB_PASSWORD_FILE=""
LOG_FILE="/var/log/uhistorian-deploy.log"

DRY_RUN=0
REBUILD_VENV=0
RESET_SECRETS=0
SKIP_APT=0
SKIP_ODBC=0
SKIP_APACHE=0
SKIP_PERMS=0
SKIP_MIGRATE=0
ADMIN_USER=""
KEEP_DEFAULT_SITE=0

usage() {
    cat <<EOF
Usage: sudo $0 [options]

  --base DIR            Base directory (default: ${BASE_DIR}); project in DIR/UHist, venv in DIR/venv
  --req FILE            Requirements lock file (default: first found among
                        DIR/UHist/requirements.lock, DIR/UHist/Django-req.txt,
                        DIR/requirements.lock, <script dir>/requirements.lock)
  --server-name NAME    Apache ServerName (default: ${SERVER_NAME})
  --server-alias LIST   Apache ServerAlias, space separated (default: ${SERVER_ALIAS:-none})
  --processes N         mod_wsgi processes (default: ${WSGI_PROCESSES})
  --threads N           mod_wsgi threads per process (default: ${WSGI_THREADS})
  --db-login NAME       SQL Server login used by Django (default: ${DB_LOGIN})
  --db-password-file F  Existing file holding the SQL password; copied to SECRETS_DIR/sql/<db login>
                        (default: SECRETS_DIR/sql/<db login>_pwd if it exists)
  --secrets-group G     Group allowed to read the secrets (default: ${SECRETS_GROUP}); ${WEB_USER} is added to it
  --allowed-hosts LIST  Comma-separated ALLOWED_HOSTS written to ${ENVVARS_FILE} as UHIST_ALLOWED_HOSTS
                        (default: server name, aliases, localhost, 127.0.0.1)
  --rebuild-venv        Move the existing venv aside and recreate it
  --reset-secrets       Ask for / generate the secrets again (invalidates Django sessions)
  --skip-apt            Do not install apt packages
  --skip-odbc           Do not install the Microsoft ODBC driver
  --skip-apache         Do not create/enable the Apache site
  --skip-migrate        Do not touch the Django migration history (no --fake) and do not create an administrator
  --admin-user NAME     Create this administrator if it does not exist (password asked, or UHIST_ADMIN_PASSWORD)
  --skip-perms          Do not change ownership/permissions of the base directory
  --keep-default-site   Do not disable Apache's 000-default site
  --dry-run             Print what would be done, change nothing
  -h, --help            This help

Non-interactive run: export UHIST_DB_PASSWORD='...' before calling the script.
EOF
}

while (( $# )); do
    case "$1" in
        --base)              BASE_DIR="${2:?missing value for --base}"; shift 2 ;;
        --req)               REQ_FILE="${2:?missing value for --req}"; shift 2 ;;
        --server-name)       SERVER_NAME="${2:?missing value for --server-name}"; shift 2 ;;
        --server-alias)      (( $# >= 2 )) || die "missing value for --server-alias"
                             SERVER_ALIAS="$2"; shift 2 ;;   # may be "" for no alias
        --processes)         WSGI_PROCESSES="${2:?missing value for --processes}"; shift 2 ;;
        --threads)           WSGI_THREADS="${2:?missing value for --threads}"; shift 2 ;;
        --db-login)          DB_LOGIN="${2:?missing value for --db-login}"; shift 2 ;;
        --db-password-file)  DB_PASSWORD_FILE="${2:?missing value for --db-password-file}"; shift 2 ;;
        --secrets-group)     SECRETS_GROUP="${2:?missing value for --secrets-group}"; shift 2 ;;
        --allowed-hosts)     ALLOWED_HOSTS_VALUE="${2:?missing value for --allowed-hosts}"; shift 2 ;;
        --rebuild-venv)      REBUILD_VENV=1; shift ;;
        --reset-secrets)     RESET_SECRETS=1; shift ;;
        --skip-apt)          SKIP_APT=1; shift ;;
        --skip-odbc)         SKIP_ODBC=1; shift ;;
        --skip-apache)       SKIP_APACHE=1; shift ;;
        --skip-migrate)      SKIP_MIGRATE=1; shift ;;
        --admin-user)        ADMIN_USER="${2:?missing value for --admin-user}"; shift 2 ;;
        --skip-perms)        SKIP_PERMS=1; shift ;;
        --keep-default-site) KEEP_DEFAULT_SITE=1; shift ;;
        --dry-run)           DRY_RUN=1; shift ;;
        -h|--help)           usage; exit 0 ;;
        *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
    esac
done

PROJECT_DIR="${BASE_DIR}/UHist"
VENV_DIR="${BASE_DIR}/venv"
if [[ -z "${ALLOWED_HOSTS_VALUE}" ]]; then
    ALLOWED_HOSTS_VALUE="$(printf '%s\n' "${SERVER_NAME}" ${SERVER_ALIAS} localhost 127.0.0.1 | paste -sd, -)"
fi
VHOST_FILE="/etc/apache2/sites-available/${SITE_NAME}.conf"
APACHE_ERROR_LOG="/var/log/apache2/${SITE_NAME}_error.log"

# --------------------------------------------------------------------------
# Helpers
# --------------------------------------------------------------------------
STEP=0
step() { STEP=$((STEP + 1)); printf '\n==> [%d] %s\n' "$STEP" "$*"; }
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

venv_python_version() { "${VENV_DIR}/bin/python" -c 'import sys; print("%d.%d" % sys.version_info[:2])'; }

# --------------------------------------------------------------------------
# Logging (everything is also written to LOG_FILE)
# --------------------------------------------------------------------------
if (( ! DRY_RUN )); then
    [[ ${EUID} -eq 0 ]] || die "Run this script as root (sudo)."
    mkdir -p "$(dirname "${LOG_FILE}")"
    exec > >(tee -a "${LOG_FILE}") 2>&1
    printf '\n===== uHistorian web deployment, %s =====\n' "$(date -Is)"
fi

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

need "manage.py not found in ${PROJECT_DIR}. Copy the project there first." test -f "${PROJECT_DIR}/manage.py"
need "${PROJECT_DIR}/UHist/wsgi.py not found." test -f "${PROJECT_DIR}/UHist/wsgi.py"

if [[ -z "${REQ_FILE}" ]]; then
    for candidate in \
        "${PROJECT_DIR}/requirements.lock" \
        "${PROJECT_DIR}/Django-req.txt" \
        "${BASE_DIR}/requirements.lock" \
        "${SCRIPT_DIR}/requirements.lock"; do
        if [[ -f "${candidate}" ]]; then REQ_FILE="${candidate}"; break; fi
    done
fi
need "Requirements file not found. Use --req FILE or copy requirements.lock to ${PROJECT_DIR}/." \
     test -n "${REQ_FILE}" -a -f "${REQ_FILE:-/nonexistent}"

log "Base directory : ${BASE_DIR}"
log "Project        : ${PROJECT_DIR}"
log "Virtual env    : ${VENV_DIR}"
log "Requirements   : ${REQ_FILE:-<none>}"
log "Secrets dir    : ${SECRETS_DIR}"
log "Apache site    : ${SITE_NAME} (ServerName ${SERVER_NAME}, alias '${SERVER_ALIAS}')"
(( DRY_RUN )) && log "DRY RUN: nothing will be changed."

# The project directory is the working directory for all manage.py calls.
if [[ -d "${PROJECT_DIR}" ]]; then cd "${PROJECT_DIR}"; fi

# --------------------------------------------------------------------------
step "System packages (apt)"
# --------------------------------------------------------------------------
if (( SKIP_APT )); then
    log "Skipped (--skip-apt)."
else
    export DEBIAN_FRONTEND=noninteractive
    run apt-get update
    # build-essential / *-dev are only a fallback in case a wheel has to be compiled.
    run apt-get install -y --no-install-recommends \
        python3.12 python3.12-venv python3.12-dev \
        build-essential unixodbc unixodbc-dev \
        apache2 libapache2-mod-wsgi-py3 acl \
        curl gnupg ca-certificates
fi
need "${PYTHON_BIN} not found (install python3.12)." test -x "${PYTHON_BIN}"

# --------------------------------------------------------------------------
step "Microsoft ODBC Driver 18 for SQL Server"
# --------------------------------------------------------------------------
if (( SKIP_ODBC )); then
    log "Skipped (--skip-odbc)."
elif command -v odbcinst >/dev/null 2>&1 && odbcinst -q -d 2>/dev/null | grep -q 'ODBC Driver 18 for SQL Server'; then
    log "Already installed."
else
    tmp_deb_dir="$(mktemp -d)"
    run curl -fsSL -o "${tmp_deb_dir}/packages-microsoft-prod.deb" \
        "https://packages.microsoft.com/config/ubuntu/24.04/packages-microsoft-prod.deb"
    run dpkg -i "${tmp_deb_dir}/packages-microsoft-prod.deb"
    run apt-get update
    run env ACCEPT_EULA=Y DEBIAN_FRONTEND=noninteractive apt-get install -y msodbcsql18
    rm -rf "${tmp_deb_dir}"
fi

# --------------------------------------------------------------------------
step "Virtual environment (${VENV_DIR})"
# --------------------------------------------------------------------------
if [[ -x "${VENV_DIR}/bin/python" ]]; then
    existing_version="$(venv_python_version || echo unknown)"
    if (( REBUILD_VENV )) || [[ "${existing_version}" != "3.12" ]]; then
        if (( ! REBUILD_VENV )); then
            warn "Existing venv uses Python ${existing_version}, mod_wsgi needs 3.12: it will be rebuilt."
        fi
        backup="${VENV_DIR}.old.$(date +%Y%m%d%H%M%S)"
        log "Moving the old venv to ${backup}"
        run mv "${VENV_DIR}" "${backup}"
    else
        log "Existing venv (Python ${existing_version}) kept; packages will be re-synchronised."
    fi
fi

if [[ ! -x "${VENV_DIR}/bin/python" ]]; then
    run mkdir -p "${BASE_DIR}"
    run "${PYTHON_BIN}" -m venv "${VENV_DIR}"
fi

run "${VENV_DIR}/bin/pip" install --disable-pip-version-check --upgrade pip setuptools wheel
run "${VENV_DIR}/bin/pip" install --disable-pip-version-check -r "${REQ_FILE:-requirements.lock}"
run "${VENV_DIR}/bin/pip" check

log "Verifying imports and ODBC driver visibility..."
run "${VENV_DIR}/bin/python" - <<'PY'
import sys
import django, pyodbc
print("    Python  :", sys.version.split()[0])
print("    Django  :", django.get_version())
print("    pyodbc  :", pyodbc.version)
drivers = pyodbc.drivers()
print("    drivers :", drivers)
if "ODBC Driver 18 for SQL Server" not in drivers:
    sys.exit("ODBC Driver 18 for SQL Server is not visible to pyodbc")
PY

# --------------------------------------------------------------------------
step "Secrets (${SECRETS_DIR}, group ${SECRETS_GROUP})"
# --------------------------------------------------------------------------
# Layout expected by UHist/settings.py (read_secret):
#   ${SECRETS_DIR}/sql/<sql login>        SQL password           root:${SECRETS_GROUP} 640
#   ${SECRETS_DIR}/web/django_secret_key  Django SECRET_KEY      root:${SECRETS_GROUP} 640
# Only these two files are touched: the other files in sql/ (other components) keep their owner and mode.
SQL_SECRET_DIR="${SECRETS_DIR}/sql"
WEB_SECRET_DIR="${SECRETS_DIR}/web"
SQL_SECRET_FILE="${SQL_SECRET_DIR}/${DB_LOGIN}"
KEY_SECRET_FILE="${WEB_SECRET_DIR}/django_secret_key"

write_secret() {  # write_secret <file> <value>  (value never appears in a command line)
    ( umask 077; printf '%s' "$2" > "$1" )
    chown root:"${SECRETS_GROUP}" "$1"
    chmod 640 "$1"
}

ensure_dir() {    # create a missing directory, never touch an existing one
    [[ -d "$1" ]] || install -d -o root -g "${SECRETS_GROUP}" -m 750 "$1"
}

ensure_traversable() {   # make sure the web user can enter an existing directory, without taking it over
    local d="$1" dgrp
    runuser -u "${WEB_USER}" -- test -x "${d}" && return 0
    if command -v setfacl >/dev/null 2>&1; then
        # ACL entry: owner, group and mode of the directory stay as the installer set them.
        setfacl -m "g:${SECRETS_GROUP}:x" "${d}"
        log "${d}: ACL added so that group ${SECRETS_GROUP} can traverse it (owner/group/mode unchanged)."
    else
        dgrp="$(stat -c %G "${d}")"
        if [[ "${dgrp}" != "root" && "${dgrp}" != "UNKNOWN" ]]; then
            usermod -aG "${dgrp}" "${WEB_USER}"
            log "${d}: ${WEB_USER} added to its group '${dgrp}' (Apache must be restarted)."
        else
            chgrp "${SECRETS_GROUP}" "${d}"
            chmod g+x "${d}"
            log "${d}: group changed to ${SECRETS_GROUP} with g+x."
        fi
    fi
    runuser -u "${WEB_USER}" -- test -x "${d}" || die "${WEB_USER} still cannot traverse ${d}: check 'namei -l ${d}'."
}

if (( DRY_RUN )); then
    log "[dry-run] would create group ${SECRETS_GROUP} and add ${WEB_USER} to it."
    log "[dry-run] would write/keep ${SQL_SECRET_FILE} and ${KEY_SECRET_FILE} (root:${SECRETS_GROUP} 640),"
    log "[dry-run] and make ${SECRETS_DIR}, sql/ and web/ traversable by ${SECRETS_GROUP}."
else
    # --- group and membership ---
    getent group "${SECRETS_GROUP}" >/dev/null || groupadd --system "${SECRETS_GROUP}"
    if ! id -nG "${WEB_USER}" | tr ' ' '\n' | grep -qx "${SECRETS_GROUP}"; then
        usermod -aG "${SECRETS_GROUP}" "${WEB_USER}"
        log "${WEB_USER} added to group ${SECRETS_GROUP} (Apache must be restarted to pick it up)."
    fi

    # --- directories ---
    ensure_dir "${SECRETS_DIR}"
    ensure_dir "${SQL_SECRET_DIR}"
    ensure_dir "${WEB_SECRET_DIR}"
    for d in "${SECRETS_DIR}" "${SQL_SECRET_DIR}" "${WEB_SECRET_DIR}"; do ensure_traversable "${d}"; done

    # --- SQL password ---
    if [[ -n "${DB_PASSWORD_FILE}" ]]; then
        [[ -f "${DB_PASSWORD_FILE}" ]] || die "--db-password-file: ${DB_PASSWORD_FILE} does not exist."
        install -o root -g "${SECRETS_GROUP}" -m 640 "${DB_PASSWORD_FILE}" "${SQL_SECRET_FILE}"
        log "${SQL_SECRET_FILE}: copied from ${DB_PASSWORD_FILE}"
    elif [[ -s "${SQL_SECRET_FILE}" ]] && (( ! RESET_SECRETS )); then
        log "${SQL_SECRET_FILE}: kept (use --reset-secrets to replace)."
    elif [[ -s "${SQL_SECRET_FILE}_pwd" ]] && (( ! RESET_SECRETS )); then
        install -o root -g "${SECRETS_GROUP}" -m 640 "${SQL_SECRET_FILE}_pwd" "${SQL_SECRET_FILE}"
        log "${SQL_SECRET_FILE}: copied from ${SQL_SECRET_FILE}_pwd (original left untouched)."
    else
        db_password="${UHIST_DB_PASSWORD:-}"
        if [[ -z "${db_password}" ]]; then
            [[ -t 0 ]] || die "No terminal to ask for the SQL password. Export UHIST_DB_PASSWORD and retry."
            while :; do
                IFS= read -rsp "    SQL Server password for login ${DB_LOGIN}: " db_password; echo
                IFS= read -rsp "    Confirm password: " db_password2; echo
                [[ -n "${db_password}" && "${db_password}" == "${db_password2}" ]] && break
                warn "Empty or different passwords, try again."
            done
            unset db_password2
        fi
        write_secret "${SQL_SECRET_FILE}" "${db_password}"
        unset db_password
        log "${SQL_SECRET_FILE}: written."
    fi

    # --- Django SECRET_KEY ---
    if [[ -s "${KEY_SECRET_FILE}" ]] && (( ! RESET_SECRETS )); then
        log "${KEY_SECRET_FILE}: kept (use --reset-secrets to replace)."
    else
        secret_key="$("${VENV_DIR}/bin/python" -c \
            'from django.core.management.utils import get_random_secret_key as g; print(g(), end="")')"
        write_secret "${KEY_SECRET_FILE}" "${secret_key}"
        unset secret_key
        log "${KEY_SECRET_FILE}: generated."
    fi

    # Both files: owner root, group ${SECRETS_GROUP}, 640 (also when they already existed).
    chown root:"${SECRETS_GROUP}" "${SQL_SECRET_FILE}" "${KEY_SECRET_FILE}"
    chmod 640 "${SQL_SECRET_FILE}" "${KEY_SECRET_FILE}"

    for f in "${SQL_SECRET_FILE}" "${KEY_SECRET_FILE}"; do
        runuser -u "${WEB_USER}" -- test -r "${f}" \
            || die "${WEB_USER} cannot read ${f}: check group ${SECRETS_GROUP} (membership of ${WEB_USER}, mode 640) and the parent directories."
    done
    log "Secrets readable by ${WEB_USER}."
fi

if [[ -f "${PROJECT_DIR}/UHist/settings.py" ]]; then
    grep -Eq "read_secret\(['\"]${DB_LOGIN}['\"]" "${PROJECT_DIR}/UHist/settings.py" \
        || warn "settings.py should use read_secret('${DB_LOGIN}', 'sql') for the database PASSWORD."
fi

# --------------------------------------------------------------------------
step "File permissions"
# --------------------------------------------------------------------------
if (( SKIP_PERMS )); then
    log "Skipped (--skip-perms)."
else
    # root owns the code; the web user can read it (and execute what is already executable).
    run chown -R root:"${WEB_USER}" "${BASE_DIR}"
    run chmod -R u=rwX,g=rX,o= "${BASE_DIR}"
    parent_dir="$(dirname "${BASE_DIR}")"
    if [[ "${parent_dir}" != "/" ]]; then
        run chmod o+x "${parent_dir}"     # traverse only, so ${WEB_USER} can reach ${BASE_DIR}
    fi
fi

# --------------------------------------------------------------------------
step "Django checks and static files"
# --------------------------------------------------------------------------
as_web() { run runuser -u "${WEB_USER}" -- env "UHIST_ALLOWED_HOSTS=${ALLOWED_HOSTS_VALUE}" "$@"; }

if [[ -f "${PROJECT_DIR}/UHist/settings.py" ]] && ! grep -Eq "['\"]USER['\"][[:space:]]*:[[:space:]]*['\"]${DB_LOGIN}['\"]" "${PROJECT_DIR}/UHist/settings.py"; then
    warn "DATABASES 'USER' in UHist/settings.py is not '${DB_LOGIN}': update it to the new SQL login name."
fi

# STATIC_ROOT / STATIC_URL come from settings.py (they decide where collectstatic writes and what Apache serves).
if (( ! DRY_RUN )); then
    settings_out="$(runuser -u "${WEB_USER}" -- env "UHIST_ALLOWED_HOSTS=${ALLOWED_HOSTS_VALUE}" \
        "${VENV_DIR}/bin/python" "${PROJECT_DIR}/manage.py" shell -c \
        "from django.conf import settings as s; print('STATIC_ROOT=' + str(s.STATIC_ROOT)); print('STATIC_URL=' + str(s.STATIC_URL))")" \
        || die "Django settings cannot be loaded (see the error above)."
    found_root="$(sed -n 's/^STATIC_ROOT=//p' <<<"${settings_out}" | tail -n 1)"
    found_url="$(sed -n 's/^STATIC_URL=//p' <<<"${settings_out}" | tail -n 1)"
    if [[ -n "${found_root}" && "${found_root}" != "None" ]]; then
        STATIC_ROOT="${found_root%/}"
    else
        warn "STATIC_ROOT is not set in settings.py; using ${STATIC_ROOT}."
    fi
    if [[ "${found_url}" == /* ]]; then
        STATIC_URL="${found_url%/}/"
    else
        warn "STATIC_URL '${found_url}' is not a local path; using ${STATIC_URL} for the Apache alias."
    fi
fi
log "STATIC_ROOT=${STATIC_ROOT}  STATIC_URL=${STATIC_URL}"
run install -d -o "${WEB_USER}" -g "${WEB_USER}" -m 755 "${STATIC_ROOT}"

as_web "${VENV_DIR}/bin/python" "${PROJECT_DIR}/manage.py" check --deploy
as_web "${VENV_DIR}/bin/python" "${PROJECT_DIR}/manage.py" collectstatic --noinput

log "Database connection test (non-fatal)..."
if (( DRY_RUN )); then
    log "[dry-run] manage.py shell: SELECT DB_NAME(), SUSER_SNAME()"
else
    if runuser -u "${WEB_USER}" -- "${VENV_DIR}/bin/python" "${PROJECT_DIR}/manage.py" shell -c \
        "from django.db import connection as c; cur=c.cursor(); cur.execute('SELECT DB_NAME(), SUSER_SNAME()'); print('    connected:', cur.fetchone())"; then
        :
    else
        warn "Cannot connect to SQL Server yet (login, password, grants?). The web site will fail until this works."
    fi
fi

# --------------------------------------------------------------------------
step "Django migration history and first administrator"
# --------------------------------------------------------------------------
dj_shell() {  # dj_shell <python code> : run code in "manage.py shell" as the web user (stdin is passed through)
    runuser -u "${WEB_USER}" -- env "UHIST_ALLOWED_HOSTS=${ALLOWED_HOSTS_VALUE}" ${DJ_EXTRA_ENV:-} \
        "${VENV_DIR}/bin/python" "${PROJECT_DIR}/manage.py" shell -c "$1"
}

if (( SKIP_MIGRATE )); then
    log "Skipped (--skip-migrate)."
elif (( DRY_RUN )); then
    log "[dry-run] would check that all model tables exist, then record the pending migrations as applied (like 'migrate --fake')"
    log "[dry-run] only if every pending migration belongs to an app with an empty history (first deployment)."
    [[ -n "${ADMIN_USER}" ]] && log "[dry-run] would create administrator '${ADMIN_USER}' if it does not exist."
else
    state="$(dj_shell "
from django.db import connection as c
from django.db.migrations.executor import MigrationExecutor
have = set(c.introspection.table_names())
need = set(c.introspection.django_table_names(only_existing=False))
ex = MigrationExecutor(c)
applied_apps = {k[0] for k in ex.loader.applied_migrations}
pending_apps = sorted({m.app_label for m, _ in ex.migration_plan(ex.loader.graph.leaf_nodes())})
print('MISSING=' + ','.join(sorted(need - have)))
print('HISTORY_TABLE=' + str('django_migrations' in have))
print('FAKE_APPS=' + ' '.join(a for a in pending_apps if a not in applied_apps))
print('REAL_APPS=' + ' '.join(a for a in pending_apps if a in applied_apps))
")" || die "Cannot inspect the Django migration state (see the error above)."
    missing="$(sed -n 's/^MISSING=//p' <<<"${state}" | tail -n 1)"
    has_history="$(sed -n 's/^HISTORY_TABLE=//p' <<<"${state}" | tail -n 1)"
    fake_apps="$(sed -n 's/^FAKE_APPS=//p' <<<"${state}" | tail -n 1)"
    real_apps="$(sed -n 's/^REAL_APPS=//p' <<<"${state}" | tail -n 1)"

    if [[ -z "${fake_apps}" && -z "${real_apps}" ]]; then
        log "Migration history is up to date."
    elif [[ -n "${real_apps}" ]]; then
        warn "Schema migrations are pending for: ${real_apps}. Nothing was changed."
        warn "Apply them with a privileged SQL login (backup first); ${DB_LOGIN} has no DDL rights."
    elif [[ "${has_history}" != "True" ]]; then
        warn "The table django_migrations does not exist: create the schema with the database deployment first."
    elif [[ -n "${missing}" ]]; then
        warn "Model tables missing from the database: ${missing}"
        warn "The schema is incomplete: run the database deployment first. Migration history left untouched."
    else
        log "First deployment: every model table exists; recording the migrations of (${fake_apps}) as applied."
        # Equivalent of "migrate --fake", but without Django's history-consistency check, which fails when an
        # app migration (e.g. scadmin) is already recorded while the migrations it depends on (auth...) are not.
        recorded="$(dj_shell "
from django.db import connection as c
from django.db.migrations.executor import MigrationExecutor
from django.db.migrations.recorder import MigrationRecorder
ex = MigrationExecutor(c)
rec = MigrationRecorder(c)
n = 0
for mig, _ in ex.migration_plan(ex.loader.graph.leaf_nodes()):
    rec.record_applied(mig.app_label, mig.name)
    n += 1
print('RECORDED=' + str(n))
" | sed -n 's/^RECORDED=//p' | tail -n 1)" || die "Could not record the migration history."
        log "${recorded:-0} migrations recorded as applied."
        # Nothing is left to apply; this only fires post_migrate (content types and permissions rows).
        runuser -u "${WEB_USER}" -- env "UHIST_ALLOWED_HOSTS=${ALLOWED_HOSTS_VALUE}" \
            "${VENV_DIR}/bin/python" "${PROJECT_DIR}/manage.py" migrate --noinput
    fi

    # --- first administrator (only when asked) ---
    if [[ -n "${ADMIN_USER}" ]]; then
        [[ "${ADMIN_USER}" =~ ^[A-Za-z0-9_.@+-]+$ ]] || die "--admin-user: only letters, digits and _ . @ + - are allowed."
        DJ_EXTRA_ENV="UHIST_NEW_ADMIN=${ADMIN_USER}"
        exists="$(dj_shell "
import os
from django.contrib.auth import get_user_model
U = get_user_model()
print('ADMIN_EXISTS=' + str(U.objects.filter(**{U.USERNAME_FIELD: os.environ['UHIST_NEW_ADMIN']}).exists()))
" | sed -n 's/^ADMIN_EXISTS=//p' | tail -n 1)" || die "Cannot query the user table (schema not deployed?)."
        if [[ "${exists}" == "True" ]]; then
            log "Administrator '${ADMIN_USER}' already exists: left unchanged."
        else
            admin_pw="${UHIST_ADMIN_PASSWORD:-}"
            if [[ -z "${admin_pw}" ]]; then
                [[ -t 0 ]] || die "No terminal to ask for the administrator password. Export UHIST_ADMIN_PASSWORD and retry."
                while :; do
                    IFS= read -rsp "    Password for new administrator '${ADMIN_USER}': " admin_pw; echo
                    IFS= read -rsp "    Confirm password: " admin_pw2; echo
                    [[ -n "${admin_pw}" && "${admin_pw}" == "${admin_pw2}" ]] && break
                    warn "Empty or different passwords, try again."
                done
                unset admin_pw2
            fi
            # The password goes through stdin: never on a command line or in the environment.
            result="$(printf '%s\n' "${admin_pw}" | dj_shell "
import os, sys
from django.contrib.auth import get_user_model
from django.contrib.auth.password_validation import validate_password
from django.core.exceptions import ValidationError
U = get_user_model()
pw = sys.stdin.readline().rstrip('\n')
try:
    validate_password(pw)
except ValidationError as e:
    print('ADMIN_RESULT=invalid: ' + ' '.join(e.messages))
    raise SystemExit(3)
u = U(**{U.USERNAME_FIELD: os.environ['UHIST_NEW_ADMIN']})
u.set_password(pw)
for f, v in (('is_active', True), ('is_staff', True), ('is_superuser', True), ('ConfigAccess', 1), ('WriteAccess', 1), ('ReadAccess', 1)):
    if hasattr(u, f):
        setattr(u, f, v)
u.save()
print('ADMIN_RESULT=created')
" | sed -n 's/^ADMIN_RESULT=//p' | tail -n 1)" || true
            unset admin_pw
            if [[ "${result}" == "created" ]]; then
                log "Administrator '${ADMIN_USER}' created (access rights: configuration, write, read)."
            else
                die "Administrator not created: ${result:-see the error above}"
            fi
        fi
        DJ_EXTRA_ENV=""
    else
        log "No administrator requested (use --admin-user NAME to create one if none exists)."
    fi
fi

# --------------------------------------------------------------------------
step "Apache virtual host (${SITE_NAME})"
# --------------------------------------------------------------------------
if (( SKIP_APACHE )); then
    log "Skipped (--skip-apache). Restart Apache yourself so it picks up the group ${SECRETS_GROUP} and UHIST_ALLOWED_HOSTS."
else
    alias_line=""
    [[ -n "${SERVER_ALIAS// }" ]] && alias_line="    ServerAlias ${SERVER_ALIAS}"

    vhost_tmp="$(mktemp)"
    cat > "${vhost_tmp}" <<EOF
<VirtualHost *:80>
    ServerName ${SERVER_NAME}
${alias_line}

    ErrorLog  \${APACHE_LOG_DIR}/${SITE_NAME}_error.log
    CustomLog \${APACHE_LOG_DIR}/${SITE_NAME}_access.log combined

    # python-home: the virtual environment; python-path: folder containing the "UHist" package
    WSGIDaemonProcess ${SITE_NAME} \\
        python-home=${VENV_DIR} \\
        python-path=${PROJECT_DIR} \\
        processes=${WSGI_PROCESSES} threads=${WSGI_THREADS} \\
        display-name=%{GROUP}
    WSGIProcessGroup ${SITE_NAME}
    WSGIApplicationGroup %{GLOBAL}
    WSGIScriptAlias / ${PROJECT_DIR}/UHist/wsgi.py

    <Directory ${PROJECT_DIR}/UHist>
        <Files wsgi.py>
            Require all granted
        </Files>
    </Directory>

    Alias ${STATIC_URL} ${STATIC_ROOT}/
    <Directory ${STATIC_ROOT}>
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

    # ALLOWED_HOSTS is read by settings.py from UHIST_ALLOWED_HOSTS (environment of the Apache service).
    if (( DRY_RUN )); then
        log "[dry-run] would set UHIST_ALLOWED_HOSTS='${ALLOWED_HOSTS_VALUE}' in ${ENVVARS_FILE}"
    else
        [[ -f "${ENVVARS_FILE}.orig-uhistorian" ]] || cp -a "${ENVVARS_FILE}" "${ENVVARS_FILE}.orig-uhistorian"
        sed -i '/^# BEGIN uhistorian$/,/^# END uhistorian$/d' "${ENVVARS_FILE}"
        {
            echo '# BEGIN uhistorian'
            echo "export UHIST_ALLOWED_HOSTS='${ALLOWED_HOSTS_VALUE}'"
            echo '# END uhistorian'
        } >> "${ENVVARS_FILE}"
        log "UHIST_ALLOWED_HOSTS='${ALLOWED_HOSTS_VALUE}' set in ${ENVVARS_FILE}"
    fi

    run a2enmod wsgi
    (( KEEP_DEFAULT_SITE )) || run a2dissite 000-default
    run a2ensite "${SITE_NAME}"

    # mod_wsgi must be linked against the same Python minor version as the venv.
    wsgi_so="/usr/lib/apache2/modules/mod_wsgi.so"
    if [[ -f "${wsgi_so}" ]] && ! ldd "${wsgi_so}" 2>/dev/null | grep -q 'libpython3\.12'; then
        warn "mod_wsgi.so is not linked against Python 3.12; the venv (3.12) may not load."
    fi

    run apache2ctl configtest
    run systemctl enable apache2
    run systemctl restart apache2
fi

# --------------------------------------------------------------------------
step "Smoke test"
# --------------------------------------------------------------------------
if (( DRY_RUN || SKIP_APACHE )); then
    log "Skipped."
else
    sleep 2
    code="$(curl -s -o /dev/null -w '%{http_code}' -H "Host: ${SERVER_NAME}" http://127.0.0.1/ || true)"
    case "${code}" in
        2??|3??) log "HTTP ${code} from http://127.0.0.1/ -> OK" ;;
        *)       warn "HTTP ${code:-none} from http://127.0.0.1/. Check: sudo tail -n 50 ${APACHE_ERROR_LOG}" ;;
    esac
fi

# --------------------------------------------------------------------------
cat <<EOF

==> Done.

    Site            : http://${SERVER_NAME}/   (alias: ${SERVER_ALIAS:-none})
    Apache error log: ${APACHE_ERROR_LOG}
    Deployment log  : ${LOG_FILE}

    Remaining manual items:
      - SQL Server: login ${DB_LOGIN} with db_datareader, db_datawriter and the GRANT EXECUTE statements.
      - Host names allowed by Django: UHIST_ALLOWED_HOSTS in ${ENVVARS_FILE} (currently: ${ALLOWED_HOSTS_VALUE}).
      - Schema migrations are never applied by this script (history is only recorded on a first deployment). Check with:
          sudo -u ${WEB_USER} ${VENV_DIR}/bin/python ${PROJECT_DIR}/manage.py showmigrations
    After a code change:  sudo touch ${PROJECT_DIR}/UHist/wsgi.py
EOF
