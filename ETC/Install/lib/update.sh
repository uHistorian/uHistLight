# shellcheck shell=bash
#
# lib/update.sh - Common part of the update: versions, stages, safety net. Sourced by
# update.sh (SQL Server) and uhist-db-deploy-pg/update.sh (PostgreSQL), after
# lib/common.sh and lib/progress.sh.
#
# The script that sources it sets INSTALL_DIR, KIT_ROOT and UH_ROOT, and defines:
#   u1_checks u2_packages u3_stop u4_backup u5_programs u6_database u7_start
#   do_rollback check_report write_version prune_backups validate_command
#
# Modified by     Date         Comments
# M. Daigle       29DEC2026    First version, taken from update.sh.

BACKUP_ROOT="${UH_BACKUP_DIR:-/var/backups/uhistorian-update}"
SETTLE_SECONDS="${UH_SETTLE_SECONDS:-20}"
KEEP_BACKUPS=2
CHECK=0; ASSUME_YES=0; FORCE=0; VERBOSE=0; TEST_ROLLBACK=0
PHASE="none"      # none -> stopped -> done

update_args() {
    while (( $# )); do
        case "$1" in
            --check)         CHECK=1; shift ;;
            --yes|-y)        ASSUME_YES=1; shift ;;
            --force)         FORCE=1; shift ;;
            --verbose)       VERBOSE=1; shift ;;
            --test-rollback) TEST_ROLLBACK=1; shift ;;
            -h|--help)       sed -n '2,/^set -E/p' "${INSTALL_DIR}/update.sh" | sed '$d' | sed 's/^# \{0,1\}//'; exit 0 ;;
            *) die "Unknown option: $1 (use --help)" ;;
        esac
    done
}

# 0 if version $1 is strictly newer than $2 ("1.1-beta2" comes before "1.1").
newer() {
    [[ "$1" != "$2" && "$(printf '%s\n%s\n' "${1//-/\~}" "${2//-/\~}" | sort -V | tail -n 1)" == "${1//-/\~}" ]]
}

# Versions, lock, log and work folder. Nothing of uHistorian is changed.
update_begin() {
    [[ "$(realpath "${KIT_ROOT}")" != "$(realpath "${UH_ROOT}")" ]] \
        || die "This is the installed copy. Run update.sh from the folder of the NEW kit."
    OLD_VERSION="$(cat "${UH_ROOT}/VERSION" 2>/dev/null || echo "unknown")"
    NEW_VERSION="$(cat "${KIT_ROOT}/VERSION" 2>/dev/null || echo "unknown")"
    [[ "${NEW_VERSION}" != "unknown" ]] || die "No VERSION file in ${KIT_ROOT}: use a kit built by build-release.sh."
    if [[ "${OLD_VERSION}" != "unknown" ]] && ! newer "${NEW_VERSION}" "${OLD_VERSION}" && (( ! FORCE )); then
        die "Version ${OLD_VERSION} is installed, this kit is ${NEW_VERSION}: nothing to do (--force to apply it anyway)."
    fi

    # Only one installer or update at a time.
    install -d -m 755 "$(dirname "${UH_STATE_DIR}")"
    exec 9>"${UH_STATE_DIR%/}.lock"
    flock -n 9 || die "Another installation or update is running."

    umask 022
    log_start "uHistorian update"
    printf '\nuHistorian update: version %s installed, version %s in this kit\n' "${OLD_VERSION}" "${NEW_VERSION}"

    WORK="$(mktemp -d)"
    TS="$(date +%Y%m%d-%H%M%S)"
    BACKUP="${BACKUP_ROOT}/update-${TS}"
    trap finish EXIT
}

# Files of the kit, relative paths. The same exclusions as the installer.
kit_files() {
    ( cd "${KIT_ROOT}" && find . \( -name .git -o -name __pycache__ -o -name venv -o -path ./DATA -o -path ./LOG \) -prune \
        -o \( -type f -o -type l \) ! -name '*.pyc' ! -name .gitignore \
           ! -path ./install.sh ! -path ./update.sh ! -path ./VERSION \
           ! -path ./WEB/FLASK/REST/uhistorian.crt ! -path ./WEB/FLASK/REST/uhistorian-ssl.conf -print )
}

# The files of the kit which are not installed yet: removed by a return to the previous version.
list_new_files() {  # list_new_files <list of the kit> <output>
    local f
    while read -r f; do
        [[ -e "${UH_ROOT}/${f}" || -L "${UH_ROOT}/${f}" ]] || printf '%s\n' "${f}"
    done < "$1" > "$2"
}

# The units of uHistorian: the services and one unit per interface instance.
uh_units() {
    local f
    for f in "${UNIT_DIR}"/uh*.service; do
        [[ -e "${f}" ]] || continue
        f="${f##*/}"
        [[ "${f}" == uhist-* ]] || printf '%s\n' "${f%.service}"
    done
}

# One line per unit in $WORK/units: name, active state, "enabled at boot" state.
record_units() {
    local unit
    : > "${WORK}/units"
    while read -r unit <&3; do
        printf '%s %s %s\n' "${unit}" \
            "$(systemctl is-active "${unit}" 2>/dev/null || true)" \
            "$(systemctl is-enabled "${unit}" 2>/dev/null || true)" >> "${WORK}/units"
    done 3< <(uh_units)
    echo "Services found:"; sed 's/^/  /' "${WORK}/units"
}

# Services chosen by the user stay disabled: put back the "enabled at boot" state.
restore_enabled() {
    local unit enabled
    while read -r unit _ enabled <&3; do
        case "${enabled}" in
            enabled)  systemctl enable --quiet "${unit}" ;;
            disabled) systemctl disable --quiet "${unit}" ;;
        esac
    done 3< "${WORK}/units"
}

# A service that does not start must not prevent the others: check_units reports it.
start_unit() {
    systemctl start "$1" || echo "WARNING: $1 did not start."
}

# Every service that ran before must still run, without restarting again and again.
check_units() {
    local unit active bad=0
    sleep "${SETTLE_SECONDS}"
    while read -r unit active _ <&3; do
        [[ "${active}" == "active" ]] || continue
        if [[ "$(systemctl is-active "${unit}" 2>/dev/null || true)" != "active" \
              || "$(systemctl show -p NRestarts --value "${unit}" 2>/dev/null || echo 0)" != "0" ]]; then
            echo "  [FAIL] Service ${unit} does not keep running: sudo journalctl -u ${unit} -n 30"
            bad=1
        fi
    done 3< "${WORK}/units"
    return ${bad}
}

validate_failures() {  # validate_failures <report>: names of the failed checks, one per line
    { grep -E '^ *\[FAIL\] ' "$1" || true; } | sed -E 's/^ *\[FAIL\] //' | cut -c1-30 | sed -E 's/[[:space:]]+$//' | sort -u
}

# Compare the report made after the update with the one made before; stops on a new failure.
judge_update() {  # judge_update <units are fine: 0|1> <report after>
    local ok="$1" new
    sed 's/^/    | /' "$2"      # whole report in the log, not on the screen
    validate_failures "$2" > "${WORK}/after.fail"
    new="$(comm -13 "${WORK}/before.fail" "${WORK}/after.fail")"
    if [[ -n "${new}" ]]; then ok=0; sed 's/^/  [FAIL] new since the update: /' <<<"${new}"; fi
    (( ok )) || die "The new version does not work as the previous one did."
    (( ! TEST_ROLLBACK )) || die "Test of the return to the previous version (--test-rollback)."
}

rollback() {
    local rc
    set +e
    echo
    say "Returning to the previous version (${OLD_VERSION})..."
    printf '\n== Return to the previous version ==\n' >> "${UH_LOG}"
    ( set -e; do_rollback ) >> "${UH_LOG}" 2>&1 < /dev/null
    rc=$?
    set -e
    if (( rc == 0 )); then
        if [[ -s "${WORK}/rollback.units" ]]; then say "The previous version is back, but not everything runs:"
        else say "The previous version is back. Check it:  $(validate_command)"; fi
        if [[ -s "${WORK}/rollback.units" ]]; then say "$(cat "${WORK}/rollback.units")"; fi
    else
        say "${C_RED}THE RETURN TO THE PREVIOUS VERSION FAILED.${C_OFF} Do not run the update again."
        say "Safety copies: ${BACKUP}. Send ${UH_LOG} to get help."
    fi
}

finish() {
    local rc=$?
    trap - EXIT
    trap '' INT TERM HUP
    if [[ "${PHASE}" == "stopped" ]]; then rollback; (( rc != 0 )) || rc=1; fi
    rm -rf -- "${WORK:?}"
    exit "${rc}"
}

stop_stage() {  # replaces the one of the installer (Ctrl+C during a stage)
    trap - INT TERM
    [[ -n "${STAGE_PID}" ]] && kill -TERM -- "-${STAGE_PID}" 2>/dev/null
    wait "${STAGE_PID}" 2>/dev/null || true
    printf '\n'
    say "Interrupted."
    exit 130
}

stage() {  # stage <number> <title> <function>
    run_stage "$1" "$2" "$3"
    (( STAGE_RC == 0 )) || { echo; echo "The update stopped. Full log: ${UH_LOG}"; exit 1; }
}

update_run() {
    local go
    if (( CHECK )); then
        u1_checks >/dev/null
        echo
        check_report
        if [[ -s "${WORK}/pending" ]]; then
            echo "  Database updates      :"; sed 's/^/      /' "${WORK}/pending"
        else echo "  Database updates      : none"; fi
        sed 's/^/  [WARN] failing now: /' "${WORK}/before.fail"
        echo
        echo "Check only: nothing was changed."
        exit 0
    fi

    if (( ! ASSUME_YES )); then
        [[ -t 0 ]] || die "No terminal: use --yes."
        echo
        echo "uHistorian stops during the update (a few minutes): no data is collected during that time."
        read -r -p "Update from ${OLD_VERSION} to ${NEW_VERSION}? [y/N] " go
        [[ "${go}" =~ ^[YyOo]$ ]] || { echo "Cancelled. Nothing was changed."; exit 0; }
    fi

    log_end_copy
    # A lost connection (SSH) must not stop the update half-way: it goes on, the log tells the result.
    trap 'exec > /dev/null 2>&1' HUP
    export DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l
    echo
    (( VERBOSE )) || echo "Details: ${UH_LOG}"
    echo

    # shellcheck disable=SC2034  # read by lib/progress.sh
    STAGE_TOTAL=7
    stage 1 "Checks"                       u1_checks
    stage 2 "Download of the new packages" u2_packages
    PHASE="stopped"
    stage 3 "Stop of uHistorian"           u3_stop
    stage 4 "Safety copy"                  u4_backup
    stage 5 "New programs"                 u5_programs
    stage 6 "Database updates"             u6_database
    stage 7 "Start and validation"         u7_start
    PHASE="done"

    write_version
    prune_backups

    say ""
    say "${C_GRN}uHistorian ${NEW_VERSION} is installed and running.${C_OFF}"
    say "  Safety copies of version ${OLD_VERSION}: ${BACKUP}"
    say "  Log: ${UH_LOG}"
}

# Folders of safety copies beyond the last ones (made by this script only).
old_backups() {
    find "${BACKUP_ROOT}" -mindepth 1 -maxdepth 1 -type d -name 'update-*' | sort -r | tail -n "+$(( KEEP_BACKUPS + 1 ))"
}
