#!/usr/bin/env bash
#
# update.sh - Update an installed uHistorian with the kit that holds this script
# (SQL Server; a Raspberry Pi with PostgreSQL is handled by uhist-db-deploy-pg/update.sh).
# The data, the passwords, the certificate and the settings are kept.
#
# Stages, in this order:
#   1  Checks                        (changes nothing)
#   2  Download of the new packages  (changes nothing)
#   3  Stop of uHistorian
#   4  Safety copy of the database and of the programs
#   5  New programs
#   6  Database updates
#   7  Start and validation
# A failure in stages 3 to 7 puts the previous version back.
#
# Modified by     Date         Comments
# M. Daigle       29DEC2026    First version.
# M. Daigle       29DEC2026    Common part moved to lib/update.sh; Raspberry Pi handed to its own script.
#
# Usage:  sudo ./update.sh [options]        from the folder of the NEW kit
#         sudo uh-update ARCHIVE [options]  same, from the downloaded archive
#
# Options:
#   --check           Show what the update would do; change nothing
#   --yes             Do not ask for the confirmation
#   --force           Accept the same or an older version
#   --verbose         Show every message (they are always in the log)
#   --test-rollback   Do the update, then put the previous version back (test of the safety net)
#   -h, --help        This help

set -Eeuo pipefail

INSTALL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KIT_ROOT="$(cd "${INSTALL_DIR}/../.." && pwd)"
export UH_LOG="${UH_LOG:-/var/log/uhistorian-update.log}"
# shellcheck source=lib/common.sh
source "${INSTALL_DIR}/lib/common.sh"
# shellcheck source=lib/progress.sh
source "${INSTALL_DIR}/lib/progress.sh"
# shellcheck source=lib/update.sh
source "${INSTALL_DIR}/lib/update.sh"
# shellcheck source=lib/dbupdate.sh
source "${INSTALL_DIR}/lib/dbupdate.sh"

UNIT_DIR="${UH_UNIT_DIR:-/etc/systemd/system}"
ENVVARS_FILE="${UH_ENVVARS_FILE:-/etc/apache2/envvars}"
SBIN_DIR="${UH_SBIN_DIR:-/usr/local/sbin}"
UPDATES_DIR="${INSTALL_DIR}/uhist-db-deploy/updates"
SQL_BACKUP_DIR="${UH_ROOT}/DATA/SQLBackup"

case " $* " in *" -h "*|*" --help "*) update_args --help ;; esac
[[ ${EUID} -eq 0 ]] || die "Run the update with sudo:  sudo ./update.sh"
# Raspberry Pi (PostgreSQL): its own steps.
if [[ ! -s "${UH_SECRETS}/sys/sa" && -f "${UNIT_DIR}/uhpg-calc.service" ]]; then
    exec bash "${INSTALL_DIR}/uhist-db-deploy-pg/update.sh" "$@"
fi
update_args "$@"

# --------------------------------------------------------------------------
# Is this a system that this script can update?
# --------------------------------------------------------------------------
[[ -d "${UH_ROOT}/BIN/Main" ]] || die "No uHistorian in ${UH_ROOT}: use the installer (sudo ./install.sh)."
[[ ! -e "${UH_ROOT}/.git" ]] || die "${UH_ROOT} is a Git working copy (development server): update it with git."
[[ -s "${UH_SECRETS}/sys/sa" ]] || die "${UH_SECRETS}/sys/sa not found: this script only updates a system installed by install.sh."
if [[ -f "${UH_STATE_FILE}" ]] && ! state_done s7; then
    die "The installation is not finished: complete it first (sudo ${UH_ROOT}/ETC/Install/install.sh)."
fi
update_begin
DB_BACKUP="${SQL_BACKUP_DIR}/UHIST_preupdate_${TS}.bak"

# Python environments: name | installed requirements | new requirements (paths below the root)
web_req() {  # web_req <root>: the same choice as deploy_uhistorian_web.sh
    if [[ -f "$1/WEB/UHist/Django-req.txt" ]]; then echo "$1/WEB/UHist/Django-req.txt"
    else echo "$1/WEB/requirements.lock"; fi
}
BIN_REQ_REL="ETC/Install/uhist-deploy/requirements.lock"

req_changed() {  # req_changed bin|web
    local old new
    if [[ "$1" == bin ]]; then old="${UH_ROOT}/${BIN_REQ_REL}"; new="${KIT_ROOT}/${BIN_REQ_REL}"
    else old="$(web_req "${UH_ROOT}")"; new="$(web_req "${KIT_ROOT}")"; fi
    ! cmp -s <(tr -d '\r' < "${old}" 2>/dev/null) <(tr -d '\r' < "${new}" 2>/dev/null)
}
venv_of() { if [[ "$1" == bin ]]; then echo "${UH_ROOT}/BIN/venv"; else echo "${UH_ROOT}/WEB/venv"; fi; }
req_of()  { if [[ "$1" == bin ]]; then echo "${KIT_ROOT}/${BIN_REQ_REL}"; else web_req "${KIT_ROOT}"; fi; }

run_validate() {  # run_validate <output file>
    bash "${INSTALL_DIR}/06-validate.sh" > "$1" 2>&1 || true
    grep -q 'failure(s)' "$1" || { cat "$1"; die "The validation script did not run to its end."; }
}

# --------------------------------------------------------------------------
# Stages
# --------------------------------------------------------------------------
u1_checks() {
    local need_mb free_mb db_mb code_mb unit
    systemctl is-active --quiet mssql-server || die "SQL Server is not running: sudo systemctl start mssql-server"
    [[ "$(db_query master "SELECT COUNT(*) FROM sys.databases WHERE name = N'UHIST'" | head -n1)" == "1" ]] \
        || die "Cannot read the database UHIST with the account 'sa'."
    db_updates_pending "${UPDATES_DIR}" > "${WORK}/pending" || die "Cannot list the database updates."

    db_mb="$(db_query master "SELECT ISNULL(SUM(CAST(size AS bigint)), 0) * 8 / 1024 FROM sys.master_files WHERE database_id = DB_ID(N'UHIST')" | head -n1)"
    [[ "${db_mb}" =~ ^[0-9]+$ ]] || die "Cannot read the size of the database."
    code_mb="$(du -sm --exclude=DATA --exclude=LOG "${UH_ROOT}" | awk '{print $1}')"
    install -d -m 700 "${BACKUP_ROOT}"
    # Both copies and the new packages may be on the same disk.
    need_mb=$(( db_mb + code_mb * 2 + 1024 ))
    free_mb="$(df --output=avail -BM "${BACKUP_ROOT}" | tail -n 1 | tr -dc 0-9)"
    (( free_mb >= need_mb )) || die "Not enough disk space for the safety copies: ${need_mb} MB needed, ${free_mb} MB free."
    echo "Disk space: ${free_mb} MB free, about ${need_mb} MB needed."

    record_units

    # What already fails before the update must not cause a return to the previous version.
    run_validate "${WORK}/before.txt"
    validate_failures "${WORK}/before.txt" > "${WORK}/before.fail"
    sed 's/^/  [WARN] failing before the update: /' "${WORK}/before.fail"
}

u2_packages() {
    local v
    for v in bin web; do
        if ! req_changed "${v}"; then echo "Packages of ${v}: unchanged."; continue; fi
        [[ -x "$(venv_of "${v}")/bin/pip" ]] || die "Python environment not found: $(venv_of "${v}")"
        info "Downloading the packages of ${v}"
        # Built now, so that no download is needed once uHistorian is stopped.
        "$(venv_of "${v}")/bin/pip" wheel --disable-pip-version-check -r "$(req_of "${v}")" -w "${WORK}/wheels-${v}" \
            || die "The Python packages cannot be downloaded (Internet access?). Nothing was changed."
    done
}

stop_system() {
    local unit
    # the watchdog first, so that it does not report the others as stopped
    for unit in uhwatchdog $(awk '$1 != "uhwatchdog" {print $1}' "${WORK}/units"); do
        grep -q "^${unit} " "${WORK}/units" || continue
        systemctl stop "${unit}"
    done
    systemctl stop apache2
}

u3_stop() { stop_system; }

u4_backup() {
    local unit
    install -d -m 700 "${BACKUP_ROOT}" "${BACKUP}" "${BACKUP}/units"
    info "Copy of the database"
    id mssql >/dev/null 2>&1 && install -d -m 750 -o mssql -g mssql "${SQL_BACKUP_DIR}"
    db_sa -d master -Q "BACKUP DATABASE [UHIST] TO DISK = N'${DB_BACKUP}' WITH COPY_ONLY, INIT, CHECKSUM;
        RESTORE VERIFYONLY FROM DISK = N'${DB_BACKUP}' WITH CHECKSUM;"
    info "Copy of the programs"
    tar -C "${UH_ROOT}" --exclude=./DATA --exclude=./LOG -cf - . | gzip -1 > "${BACKUP}/programs.tar.gz"
    gzip -t "${BACKUP}/programs.tar.gz"
    while read -r unit _ <&3; do cp -p "${UNIT_DIR}/${unit}.service" "${BACKUP}/units/"; done 3< "${WORK}/units"
    echo "${OLD_VERSION}" > "${BACKUP}/version"
    echo "Safety copies: ${BACKUP} and ${DB_BACKUP}"
}

set_permissions_web() {  # as deploy_uhistorian_web.sh
    chown -R root:www-data "${UH_ROOT}/WEB"
    chmod -R u=rwX,g=rX,o= "${UH_ROOT}/WEB"
}

django_static() {
    local hosts
    hosts="$(sed -n "s/^export UHIST_ALLOWED_HOSTS='\(.*\)'$/\1/p" "${ENVVARS_FILE}" 2>/dev/null | tail -n 1)"
    ( cd "${UH_ROOT}/WEB/UHist"
      runuser -u www-data -- env "UHIST_ALLOWED_HOSTS=${hosts:-localhost,127.0.0.1}" "${UH_ROOT}/WEB/venv/bin/python" manage.py check
      runuser -u www-data -- env "UHIST_ALLOWED_HOSTS=${hosts:-localhost,127.0.0.1}" "${UH_ROOT}/WEB/venv/bin/python" manage.py collectstatic --noinput -v 0 )
}

u5_programs() {
    local v
    kit_files > "${WORK}/files"
    # remembered for a return to the previous version
    list_new_files "${WORK}/files" "${WORK}/added"

    # decided before the files are replaced
    for v in bin web; do req_changed "${v}" && touch "${WORK}/changed-${v}"; done

    info "New files"
    tar -C "${KIT_ROOT}" --no-recursion -T "${WORK}/files" -cf - | tar -C "${UH_ROOT}" --no-same-owner -xf -
    for v in bin web; do
        [[ -f "${WORK}/changed-${v}" ]] || continue
        info "Python packages of ${v}"
        "$(venv_of "${v}")/bin/pip" install --disable-pip-version-check --no-index \
            --find-links "${WORK}/wheels-${v}" -r "$(req_of "${v}")"
    done
    find "${UH_ROOT}/ETC/Install" -type f \( -name '*.sh' -o -name 'uhist-iface-service' \) -exec chmod u+x {} +

    info "Services and permissions"
    UH_BASE_DIR="${UH_ROOT}/BIN" UH_ROOT_DIR="${UH_ROOT}" UH_SECRET_BASE="${UH_SECRETS}" \
    UH_REQ_FILE="${UH_ROOT}/${BIN_REQ_REL}" \
        bash "${INSTALL_DIR}/uhist-deploy/deploy_uhist.sh" --skip-apt --no-start
    restore_enabled
    set_permissions_web
    info "Helpers of the Parameters page"
    bash "${INSTALL_DIR}/SystemFiles/install_systemfiles.sh"
    install -m 755 "${INSTALL_DIR}/uh-update" "${SBIN_DIR}/uh-update"
    info "Web site files"
    django_static
}

u6_database() {
    local name names
    db_updates_table
    if [[ ! -s "${WORK}/pending" ]]; then echo "No database update."; return 0; fi
    touch "${WORK}/db_changed"
    mapfile -t names < "${WORK}/pending"
    for name in "${names[@]}"; do
        info "Database update ${name}"
        db_updates_apply "${UPDATES_DIR}/${name}" || die "The database update ${name} failed."
    done
}

start_system() {
    local unit active enabled
    systemctl daemon-reload
    start_unit apache2
    # the watchdog last
    while read -r unit active enabled <&3; do
        [[ "${active}" == "active" || "${active}" == "activating" ]] || continue
        [[ "${unit}" != "uhwatchdog" ]] || continue
        if [[ "${unit}" =~ ^(uhmqtt|uhopenweather)([0-9]+)$ && "${enabled}" == "enabled" \
              && -x "${SBIN_DIR}/uhist-iface-service" ]]; then
            # applies a new model of the unit
            "${SBIN_DIR}/uhist-iface-service" restart "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}" || start_unit "${unit}"
        else
            start_unit "${unit}"
        fi
    done 3< "${WORK}/units"
    if grep -qE '^uhwatchdog (active|activating) ' "${WORK}/units"; then start_unit uhwatchdog; fi
}

u7_start() {
    start_system
    local ok=1
    check_units || ok=0
    run_validate "${WORK}/after.txt"
    judge_update "${ok}" "${WORK}/after.txt"
}

do_rollback() {
    local v f
    stop_system
    if [[ -f "${WORK}/added" ]]; then
        info "Previous programs"
        while read -r f; do rm -f -- "${UH_ROOT:?}/${f:?}"; done < "${WORK}/added"
        for v in bin web; do
            if [[ -d "$(venv_of "${v}")" ]]; then rm -rf -- "$(venv_of "${v}")"; fi
        done
        tar -C "${UH_ROOT}" -xzpf "${BACKUP}/programs.tar.gz"
        cp -p "${BACKUP}/units/"*.service "${UNIT_DIR}/"
        systemctl daemon-reload
        restore_enabled
        if [[ -f "${UH_ROOT}/ETC/Install/SystemFiles/install_systemfiles.sh" ]]; then
            bash "${UH_ROOT}/ETC/Install/SystemFiles/install_systemfiles.sh"
        fi
        django_static
    fi
    if [[ -f "${WORK}/db_changed" ]]; then
        info "Previous database"
        db_sa -d master -Q "ALTER DATABASE [UHIST] SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
            RESTORE DATABASE [UHIST] FROM DISK = N'${DB_BACKUP}' WITH REPLACE, CHECKSUM;
            ALTER DATABASE [UHIST] SET MULTI_USER;"
    fi
    start_system
    check_units > "${WORK}/rollback.units" || true
}

validate_command() { echo "sudo ${UH_ROOT}/ETC/Install/install.sh validate"; }

check_report() {
    local v
    for v in bin web; do
        if req_changed "${v}"; then echo "  Python packages (${v}) : to update (Internet needed)"
        else echo "  Python packages (${v}) : unchanged"; fi
    done
}

write_version() {
    echo "${NEW_VERSION}" > "${UH_ROOT}/VERSION"
    chmod 644 "${UH_ROOT}/VERSION"
}

prune_backups() {
    local d stamp
    echo "Database copy: ${DB_BACKUP}" >> "${BACKUP}/version"
    old_backups | while read -r d; do
        stamp="${d##*/update-}"
        rm -rf -- "${d:?}"
        rm -f -- "${SQL_BACKUP_DIR:?}/UHIST_preupdate_${stamp:?}.bak"
    done
    say "Database copy of version ${OLD_VERSION}: ${DB_BACKUP}"
}

update_run
