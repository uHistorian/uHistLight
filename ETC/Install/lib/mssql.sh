# shellcheck shell=bash
#
# lib/mssql.sh - Safe restart of SQL Server. Sourced, not executed.
#
# SQL Server can ignore a stop request received while it is still starting: the
# service then stays in "deactivating (stop-sigterm)". So wait until the CURRENT
# process has finished starting, and never wait for a stop without a limit.
#
# Modified by     Date         Comments
# M. Daigle       24DEC2026    First version.

MSSQL_ERRORLOG="${MSSQL_ERRORLOG:-/var/opt/mssql/log/errorlog}"

# Start time of the current process, in the format of the error log (local time).
mssql_start_time() {
    local pid started
    pid="$(systemctl show -p MainPID --value mssql-server 2>/dev/null)"
    [[ "${pid}" =~ ^[1-9][0-9]*$ ]] || return 1
    started="$(LC_ALL=C ps -o lstart= -p "${pid}" 2>/dev/null)"
    [[ -n "${started}" ]] || return 1
    LC_ALL=C date -d "${started}" '+%Y-%m-%d %H:%M:%S'
}

# Lines written before this process started are ignored: "mssql-conf setup" runs
# the engine once by itself and leaves a log that already holds both messages.
mssql_log_ready() {  # mssql_log_ready <start time>
    tr -d '\000\r' < "${MSSQL_ERRORLOG}" 2>/dev/null | awk -v t="$1" '
        substr($0, 1, 19) >= t && /^[0-9][0-9][0-9][0-9]-/ {
            if (/ready for client connections/) c = 1
            if (/Recovery is complete/)         r = 1
        }
        END { exit !(c && r) }'
}

mssql_wait_ready() {  # mssql_wait_ready <seconds>
    local end=$((SECONDS + $1)) t
    while (( SECONDS < end )); do
        if t="$(mssql_start_time)" && mssql_log_ready "${t}"; then return 0; fi
        sleep 2
    done
    return 1
}

mssql_stop() {  # mssql_stop <seconds>: normal stop, forced after the limit
    local end=$((SECONDS + $1)) state
    systemctl stop --no-block mssql-server
    while :; do
        state="$(systemctl show -p ActiveState --value mssql-server)"
        [[ "${state}" == "inactive" || "${state}" == "failed" ]] && break
        if (( SECONDS >= end )); then
            echo "SQL Server did not stop within $1 seconds: forcing the stop."
            systemctl kill -s SIGKILL mssql-server || true
            end=$((SECONDS + 30))
            while (( SECONDS < end )); do
                state="$(systemctl show -p ActiveState --value mssql-server)"
                [[ "${state}" == "inactive" || "${state}" == "failed" ]] && break 2
                sleep 1
            done
            return 1
        fi
        sleep 1
    done
    systemctl reset-failed mssql-server 2>/dev/null || true
}

mssql_restart() {
    if systemctl is-active --quiet mssql-server; then
        mssql_wait_ready "${MSSQL_READY_TIMEOUT:-180}" \
            || echo "The start of SQL Server is not confirmed by its log; continuing."
    fi
    mssql_stop "${MSSQL_STOP_TIMEOUT:-60}" || return 1
    systemctl start mssql-server || return 1
    mssql_wait_ready "${MSSQL_READY_TIMEOUT:-180}"
}
