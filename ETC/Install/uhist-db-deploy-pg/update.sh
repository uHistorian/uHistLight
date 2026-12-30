#!/usr/bin/env bash
#################################################################################
#
#   uHistorian (c) 2020-2026 - PolyForm Shield License 1.0.0, see LICENSE
#
#   Title:      uhist-db-deploy-pg/update.sh
#   By:         M.Daigle
#   Date:       29DEC2026
#
#   Update of a Raspberry Pi (PostgreSQL). Started by ETC/Install/update.sh of the
#   NEW kit, or by uh-update:   sudo uh-update uhistorian-VERSION.tar.gz
#   Same options and same safety net as on the SQL Server version (lib/update.sh).
#   The installation (folder and account) is read from the service uhpg-calc.
#
#################################################################################
set -Eeuo pipefail

PG_KIT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_DIR="$(cd "${PG_KIT}/.." && pwd)"
KIT_ROOT="$(cd "${INSTALL_DIR}/../.." && pwd)"
export UH_LOG="${UH_LOG:-/var/log/uhistorian-update.log}"
# shellcheck source=../lib/common.sh
source "${INSTALL_DIR}/lib/common.sh"
# shellcheck source=../lib/progress.sh
source "${INSTALL_DIR}/lib/progress.sh"
# shellcheck source=../lib/update.sh
source "${INSTALL_DIR}/lib/update.sh"
# shellcheck source=../lib/dbupdate_pg.sh
source "${INSTALL_DIR}/lib/dbupdate_pg.sh"

UNIT_DIR="${UH_UNIT_DIR:-/etc/systemd/system}"
SBIN_DIR="${UH_SBIN_DIR:-/usr/local/sbin}"
DB="${UHIST_DB_NAME:-uhist_proto}"
DATA_WAIT="${UH_DATA_WAIT:-90}"
CERT=/etc/ssl/uhistorian/uhistorian.crt
SITE_ENABLED=/etc/apache2/sites-enabled/uhistorian-pi.conf

update_args "$@"
[[ ${EUID} -eq 0 ]] || die "Run the update with sudo:  sudo ./update.sh"

# --------------------------------------------------------------------------
# Where is uHistorian, and which account runs it?
# --------------------------------------------------------------------------
CALC_UNIT="${UNIT_DIR}/uhpg-calc.service"
[[ -f "${CALC_UNIT}" ]] || die "No uHistorian services on this Raspberry Pi: install it first (bash install_pi.sh)."
UH_ROOT="$(sed -n 's|^ExecStart=/usr/bin/bash \(/.*\)/ETC/Install/uhist-db-deploy-pg/service_run\.sh calc$|\1|p' "${CALC_UNIT}")"
RUN_USER="$(sed -n 's/^User=//p' "${CALC_UNIT}")"
[[ "${UH_ROOT}" =~ ^/[A-Za-z0-9._/-]+$ && -d "${UH_ROOT}/BIN/Main" ]] \
    || die "Cannot find the folder of uHistorian in ${CALC_UNIT}."
[[ "${RUN_USER}" =~ ^[a-z_][a-z0-9_-]*$ && "${RUN_USER}" != root ]] && id "${RUN_USER}" >/dev/null 2>&1 \
    || die "Cannot find the account of the services in ${CALC_UNIT}."
RUN_HOME="$(getent passwd "${RUN_USER}" | cut -d: -f6)"
[[ ! -e "${UH_ROOT}/.git" ]] || die "${UH_ROOT} is a Git working copy (development): update it with git."
[[ -s "${UH_SECRETS}/pgsql/uhdb_service" && -s "${UH_SECRETS}/pgsql/uhdb_web" ]] \
    || die "The passwords of the database are missing in ${UH_SECRETS}/pgsql: finish the installation first."
PG_DIR="${UH_ROOT}/ETC/Install/uhist-db-deploy-pg"
UPDATES_DIR="${PG_KIT}/updates"
APACHE=0; [[ ! -e "${SITE_ENABLED}" ]] || APACHE=1

update_begin
chmod 755 "${WORK}"      # read by the account of the services; holds no password

as_user() { (cd /tmp && exec runuser -u "${RUN_USER}" -- env HOME="${RUN_HOME}" "$@"); }

# Python environments: services (bin) and web site (web), each with its requirement files
venv_of() { if [[ "$1" == bin ]]; then echo "${UH_ROOT}/BIN/venv"; else echo "${UH_ROOT}/WEB/venv"; fi; }
reqs_of() {
    if [[ "$1" == bin ]]; then printf '%s\n' ETC/Install/uhist-deploy/requirements.lock WEB/requirements-rest-pg.txt
    else echo WEB/requirements-pg.txt; fi
}
req_changed() {  # req_changed bin|web
    local f
    for f in $(reqs_of "$1"); do
        cmp -s <(tr -d '\r' < "${UH_ROOT}/${f}" 2>/dev/null) <(tr -d '\r' < "${KIT_ROOT}/${f}") || return 0
    done
    return 1
}
pip_args() {  # pip_args bin|web: "-r file" for every requirement file, copied where the account can read
    local f
    for f in $(reqs_of "$1"); do
        install -m 644 "${KIT_ROOT}/${f}" "${WORK}/${1}-${f##*/}"
        printf -- '-r\n%s\n' "${WORK}/${1}-${f##*/}"
    done
}

# --------------------------------------------------------------------------
# Checks of the site, the REST API and the database
# --------------------------------------------------------------------------
was_active() { grep -qE "^$1 (active|activating) " "${WORK}/units"; }

http_check() {  # http_check <name> <url> <expected status>
    local code="" i
    for (( i = 0; i < 10; i++ )); do
        code="$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 --cacert "${CERT}" "$2" || true)"
        [[ "${code}" == "$3" ]] && { res_ok "$1" "$2"; return; }
        sleep "$(( SETTLE_SECONDS > 0 ? 2 : 0 ))"
    done
    res_fail "$1" "$2 answers ${code} (${3} expected)"
}

run_validate() {  # run_validate <output file>
    {
        if (( APACHE )); then
            http_check "Web site" https://127.0.0.1/ 200
            http_check "REST API" https://127.0.0.1/taggroup/ 401
        else
            if was_active uhpg-web; then http_check "Web site" http://127.0.0.1:8000/ 200; fi
            if was_active uhpg-rest; then http_check "REST API" http://127.0.0.1:3333/taggroup/ 401; fi
        fi
        if pg_sql -d "${DB}" -c "SELECT count(*) FROM tags" >/dev/null; then res_ok "Database" "${DB}"
        else res_fail "Database" "${DB} cannot be read"; fi
    } > "$1"
}

values_since() {  # 0 if values were stored after the time $1 (SQL expression)
    [[ "$(pg_sql -d "${DB}" -c "SELECT EXISTS (SELECT 1 FROM tagdata WHERE timestamp > $1)" 2>/dev/null)" == t ]]
}

# Only a warning: how often a value is stored depends on the tags.
check_new_values() {
    local i since
    since="$(cat "${WORK}/start_time")"
    for (( i = 0; i <= DATA_WAIT; i += 5 )); do
        values_since "'${since}'" && { echo "New values are stored."; return 0; }
        (( i < DATA_WAIT )) && sleep 5
    done
    echo "  [WARN] no new value stored yet: check in Dataview in a few minutes."
}

# --------------------------------------------------------------------------
# Services
# --------------------------------------------------------------------------
stop_system() {
    local unit
    # the watchdog first, so that it does not report the others as stopped
    for unit in uhpg-watchdog $(uh_units | grep -vx uhpg-watchdog); do
        [[ -f "${UNIT_DIR}/${unit}.service" ]] || continue
        systemctl stop "${unit}"
    done
    if (( APACHE )); then systemctl stop apache2; fi
    if [[ -f "${UNIT_DIR}/uhist-backup.timer" ]]; then systemctl stop uhist-backup.timer; fi
}

# Put every service back in the state it had: enabled at boot or not, running or not.
start_system() {
    local unit active
    systemctl daemon-reload
    restore_enabled
    if (( APACHE )) && grep -qx active "${WORK}/apache"; then start_unit apache2; fi
    # the watchdog last
    while read -r unit active _ <&3; do
        [[ "${unit}" != uhpg-watchdog ]] || continue
        if [[ "${active}" == active || "${active}" == activating ]]; then
            systemctl is-active --quiet "${unit}" || start_unit "${unit}"
        else
            systemctl stop "${unit}"
        fi
    done 3< "${WORK}/units"
    if was_active uhpg-watchdog; then
        systemctl is-active --quiet uhpg-watchdog || start_unit uhpg-watchdog
    elif [[ -f "${UNIT_DIR}/uhpg-watchdog.service" ]] && grep -q '^uhpg-watchdog ' "${WORK}/units"; then
        systemctl stop uhpg-watchdog
    fi
    if [[ -f "${UNIT_DIR}/uhist-backup.timer" ]]; then
        if grep -qx disabled "${WORK}/timer"; then systemctl disable --quiet --now uhist-backup.timer
        else systemctl start uhist-backup.timer; fi
    fi
}

# Files installed outside the folder of uHistorian (no password among them).
system_files() {
    local p
    for p in "${UNIT_DIR}"/uh*.service "${UNIT_DIR}"/uh*.timer "${UNIT_DIR}/apache2.service.d/uhistorian.conf" \
             /etc/apache2/sites-available/uhistorian-pi.conf /usr/local/lib/uhistorian /var/www/uhistorian \
             "${SBIN_DIR}/uhist-backup" "${SBIN_DIR}/uhist-iface-service" "${SBIN_DIR}/uh-update" \
             /etc/uhistorian/services /etc/sudoers.d/uhist-interfaces; do
        if [[ -e "${p}" ]]; then find "${p}"; fi
    done
}

# --------------------------------------------------------------------------
# Stages
# --------------------------------------------------------------------------
u1_checks() {
    local need_mb free_mb db_mb code_mb v
    pg_sql -d "${DB}" -c "SELECT count(*) FROM tags" >/dev/null \
        || die "Cannot read the database ${DB}: sudo systemctl status postgresql"
    for v in bin web; do
        [[ -x "$(venv_of "${v}")/bin/pip" ]] || die "Python environment not found: $(venv_of "${v}")"
    done
    if systemctl is-active --quiet uhist-backup.service; then die "A backup is running: try again when it is done."; fi
    db_updates_pending "${UPDATES_DIR}" > "${WORK}/pending" || die "Cannot list the database updates."

    db_mb="$(pg_sql -d "${DB}" -c "SELECT pg_database_size(current_database()) / 1048576")"
    [[ "${db_mb}" =~ ^[0-9]+$ ]] || die "Cannot read the size of the database."
    code_mb="$(du -sm --exclude=DATA --exclude=LOG "${UH_ROOT}" | awk '{print $1}')"
    install -d -m 700 "${BACKUP_ROOT}"
    # copy of the database, its restoration if needed, copy of the programs, new packages
    need_mb=$(( db_mb * 3 + code_mb * 2 + 500 ))
    free_mb="$(df --output=avail -BM "${BACKUP_ROOT}" | tail -n 1 | tr -dc 0-9)"
    (( free_mb >= need_mb )) || die "Not enough disk space for the safety copies: ${need_mb} MB needed, ${free_mb} MB free."
    echo "Disk space: ${free_mb} MB free, about ${need_mb} MB needed."

    record_units
    if (( APACHE )); then systemctl is-active apache2 2>/dev/null > "${WORK}/apache" || true; fi
    if [[ -f "${UNIT_DIR}/uhist-backup.timer" ]]; then
        systemctl is-enabled uhist-backup.timer 2>/dev/null > "${WORK}/timer" || true
    fi

    # What already fails before the update must not cause a return to the previous version.
    run_validate "${WORK}/before.txt"
    validate_failures "${WORK}/before.txt" > "${WORK}/before.fail"
    sed 's/^/  [WARN] failing before the update: /' "${WORK}/before.fail"
    if values_since "localtimestamp - interval '5 minutes'"; then touch "${WORK}/collecting"; fi
}

u2_packages() {
    local v args
    for v in bin web; do
        if ! req_changed "${v}"; then echo "Packages of ${v}: unchanged."; continue; fi
        info "Downloading the packages of ${v}"
        mapfile -t args < <(pip_args "${v}")
        install -d -m 755 -o "${RUN_USER}" "${WORK}/wheels-${v}"
        # Built now, so that no download is needed once uHistorian is stopped.
        as_user "$(venv_of "${v}")/bin/pip" wheel --disable-pip-version-check --no-cache-dir "${args[@]}" \
            -w "${WORK}/wheels-${v}" \
            || die "The Python packages cannot be downloaded (Internet access?). Nothing was changed."
    done
}

u3_stop() {
    stop_system
    # a program started by hand would run twice
    if pgrep -f "${UH_ROOT}/(BIN/Main/Calc|BIN/Interface/PCInfo/PCInfo|WEB/UHist/manage)\.py" >/dev/null; then
        die "A uHistorian program started by hand is still running: stop it, then run the update again."
    fi
}

u4_backup() {
    local v
    install -d -m 700 "${BACKUP_ROOT}" "${BACKUP}"
    info "Copy of the database"
    as_pg pg_dump -Fc -d "${DB}" > "${BACKUP}/database.dump"
    as_pg pg_restore -f /dev/null < "${BACKUP}/database.dump"      # the whole file can be read
    # settings of the database itself are not in the copy
    pg_sql -d postgres -c "SELECT substr(c, 10) FROM (SELECT unnest(setconfig) AS c FROM pg_db_role_setting s
        JOIN pg_database d ON d.oid = s.setdatabase WHERE d.datname = '${DB}' AND s.setrole = 0) x
        WHERE c ILIKE 'timezone=%'" > "${BACKUP}/timezone"
    info "Copy of the programs"
    tar -C "${UH_ROOT}" --exclude=./DATA --exclude=./LOG --exclude=./BIN/venv --exclude=./WEB/venv -cf - . \
        | gzip -1 > "${BACKUP}/programs.tar.gz"
    gzip -t "${BACKUP}/programs.tar.gz"
    # A Python environment is changed only if its packages change: then it is copied as
    # it is (with its links), and put back the same way.
    for v in bin web; do
        req_changed "${v}" || continue
        cp -a "$(venv_of "${v}")" "${BACKUP}/venv-${v}"
        touch "${WORK}/changed-${v}"
    done
    info "Copy of the system files"
    system_files > "${BACKUP}/system.list"
    sed 's|^/||' "${BACKUP}/system.list" | tar -C / --no-recursion -T - -czpf "${BACKUP}/system.tar.gz"
    echo "${OLD_VERSION}" > "${BACKUP}/version"
    echo "Safety copies: ${BACKUP}"
}

u5_programs() {
    local v args
    kit_files > "${WORK}/files"
    # decided before the files are replaced
    if [[ -s "${WORK}/pending" ]] || ! diff -rq "${PG_DIR}/sql" "${PG_KIT}/sql" >/dev/null; then
        touch "${WORK}/schema"
    fi
    # remembered for a return to the previous version
    list_new_files "${WORK}/files" "${WORK}/added"

    info "New files"
    tar -C "${KIT_ROOT}" --no-recursion -T "${WORK}/files" -cf - | as_user tar -C "${UH_ROOT}" -xf -
    for v in bin web; do
        [[ -f "${WORK}/changed-${v}" ]] || continue
        info "Python packages of ${v}"
        mapfile -t args < <(pip_args "${v}")
        as_user "$(venv_of "${v}")/bin/pip" install --disable-pip-version-check --no-index \
            --find-links "${WORK}/wheels-${v}" "${args[@]}"
    done
    install -m 755 "${INSTALL_DIR}/uh-update" "${SBIN_DIR}/uh-update"
}

add_tables_and_accounts() { UHIST_DB_NAME="${DB}" bash "${PG_DIR}/web.sh" tables; }

u6_database() {
    local name names
    [[ ! -f "${WORK}/schema" ]] || touch "${WORK}/db_changed"
    info "New tables and accounts"
    add_tables_and_accounts
    db_updates_table
    if [[ ! -s "${WORK}/pending" ]]; then echo "No database update."; return 0; fi
    mapfile -t names < "${WORK}/pending"
    for name in "${names[@]}"; do
        info "Database update ${name}"
        db_updates_apply "${UPDATES_DIR}/${name}" || die "The database update ${name} failed."
    done
    add_tables_and_accounts      # rights of the accounts on what the updates created
}

u7_start() {
    local ok=1
    pg_sql -d "${DB}" -c "SELECT localtimestamp" > "${WORK}/start_time"
    # The installation scripts of the new version write the units, the Apache site and
    # the helpers, as during the installation.
    export SUDO_USER="${RUN_USER}" UHIST_DB_NAME="${DB}" UHIST_UNIT_DIR="${UNIT_DIR}"
    info "Services and web server"
    bash "${PG_DIR}/services.sh" install
    if [[ -f /etc/uhistorian/services/uhist-services.list ]]; then
        info "Interfaces"
        bash "${PG_DIR}/interfaces.sh" "${DB}"
    fi
    start_system
    info "Validation"
    check_units || ok=0
    run_validate "${WORK}/after.txt"
    judge_update "${ok}" "${WORK}/after.txt"
    if [[ -f "${WORK}/collecting" ]]; then info "Waiting for new values"; check_new_values; fi
}

# --------------------------------------------------------------------------
# Return to the previous version
# --------------------------------------------------------------------------
restore_database() {
    local tz
    as_pg dropdb --if-exists "${DB}_rollback"
    as_pg createdb "${DB}_rollback"
    as_pg pg_restore --exit-on-error -d "${DB}_rollback" < "${BACKUP}/database.dump"
    # swapped only once the copy is completely restored
    pg_sql -d postgres -c "SELECT pg_terminate_backend(pid) FROM pg_stat_activity
        WHERE datname IN ('${DB}', '${DB}_rollback') AND pid <> pg_backend_pid()" >/dev/null
    as_pg dropdb --if-exists "${DB}_failed"
    pg_sql -d postgres -c "ALTER DATABASE ${DB} RENAME TO ${DB}_failed"
    pg_sql -d postgres -c "ALTER DATABASE ${DB}_rollback RENAME TO ${DB}"
    tz="$(cat "${BACKUP}/timezone")"
    if [[ "${tz}" =~ ^[A-Za-z0-9_+/-]+$ ]]; then
        pg_sql -d postgres -c "ALTER DATABASE ${DB} SET timezone = '${tz}'"
    fi
    as_pg dropdb "${DB}_failed"
}

do_rollback() {
    local v f unit
    stop_system
    if [[ -f "${WORK}/added" ]]; then
        info "Previous programs"
        while read -r f; do rm -f -- "${UH_ROOT:?}/${f:?}"; done < "${WORK}/added"
        tar -C "${UH_ROOT}" -xzpf "${BACKUP}/programs.tar.gz"
        for v in bin web; do
            [[ -f "${WORK}/changed-${v}" ]] || continue
            rm -rf -- "$(venv_of "${v}")"
            cp -a "${BACKUP}/venv-${v}" "$(venv_of "${v}")"
        done
        info "Previous system files"
        # files added by the new version
        while read -r f; do
            [[ -d "${f}" ]] && continue
            if [[ "${f}" == "${UNIT_DIR}"/*.service ]]; then
                unit="${f##*/}"; systemctl disable --quiet --now "${unit%.service}" || true
            fi
            rm -f -- "${f:?}"
        done < <(comm -13 <(sort "${BACKUP}/system.list") <(system_files | sort))
        tar -C / -xzpf "${BACKUP}/system.tar.gz"
    fi
    if [[ -f "${WORK}/db_changed" ]]; then
        info "Previous database"
        restore_database
    fi
    start_system
    if (( APACHE )) && grep -qx active "${WORK}/apache"; then systemctl restart apache2; fi
    check_units > "${WORK}/rollback.units" || true
}

validate_command() { echo "sudo bash ${PG_DIR}/services.sh status"; }

check_report() {
    local v
    echo "  Installation          : ${UH_ROOT} (account ${RUN_USER}), $( (( APACHE )) && echo "HTTPS (Apache)" || echo "without HTTPS" )"
    for v in bin web; do
        if req_changed "${v}"; then echo "  Python packages (${v}) : to update (Internet needed)"
        else echo "  Python packages (${v}) : unchanged"; fi
    done
}

write_version() {
    echo "${NEW_VERSION}" > "${UH_ROOT}/VERSION"
    chmod 644 "${UH_ROOT}/VERSION"
    chown "${RUN_USER}:" "${UH_ROOT}/VERSION"
}

prune_backups() {
    local d
    old_backups | while read -r d; do rm -rf -- "${d:?}"; done
}

update_run
