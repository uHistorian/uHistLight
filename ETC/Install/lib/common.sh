#!/usr/bin/env bash
# lib/common.sh - helpers shared by install.sh, 01-check.sh and 06-validate.sh.
# Sourced, never run on its own.
#
# Modified by     Date         Comments
# M. Daigle       23DEC2026    First version.
# M. Daigle       26DEC2026    log_end_copy.
# M. Daigle       29DEC2026    Title of the log given to log_start (used by update.sh).

UH_ROOT="${UH_ROOT:-/UHist}"
UH_SECRETS="${UHIST_SECRETS_DIR:-/etc/uhistorian}"
UH_STATE_DIR="${UH_STATE_DIR:-/var/lib/uhistorian}"
UH_STATE_FILE="${UH_STATE_DIR}/install.state"
UH_LOG="${UH_LOG:-/var/log/uhistorian-install.log}"
SQLCMD="${SQLCMD:-/opt/mssql-tools18/bin/sqlcmd}"

# Colours only on a terminal (decided once, before the output is copied to the log).
if [[ -t 1 ]]; then
    C_RED=$'\033[1;31m'; C_GRN=$'\033[1;32m'; C_YEL=$'\033[1;33m'; C_BLU=$'\033[1;34m'; C_OFF=$'\033[0m'
else
    C_RED=""; C_GRN=""; C_YEL=""; C_BLU=""; C_OFF=""
fi

info() { printf '%s==>%s %s\n' "${C_BLU}" "${C_OFF}" "$*"; }
warn() { printf '%sWARNING:%s %s\n' "${C_YEL}" "${C_OFF}" "$*" >&2; }
die()  { printf '%sERROR:%s %s\n' "${C_RED}" "${C_OFF}" "$*" >&2; exit 1; }

# Copy everything printed from now on to the log file (the log never holds a
# password: secrets are read from files or typed without echo, and never printed).
log_start() {
    mkdir -p "$(dirname "${UH_LOG}")"
    touch "${UH_LOG}"; chmod 640 "${UH_LOG}"
    exec 3>&1 4>&2
    exec > >(tee -a "${UH_LOG}") 2>&1
    UH_TEE_PID=$!
    printf '\n===== %s, %s =====\n' "${1:-uHistorian installer}" "$(date -Is)"
}

# Stop the copy: the screen only gets what is printed for it.
log_end_copy() {
    exec 1>&3 2>&4 3>&- 4>&-
    wait "${UH_TEE_PID}" 2>/dev/null || true
}

# A random password of N letters and digits (at least one capital, one small letter and
# one digit: accepted by SQL Server and Django, no character that needs quoting).
gen_password() {
    local n="${1:-24}" p
    while :; do
        p="$(head -c 1024 /dev/urandom | tr -dc 'A-Za-z0-9' || true)"
        p="${p:0:n}"
        if [[ ${#p} -eq ${n} && "${p}" =~ [A-Z] && "${p}" =~ [a-z] && "${p}" =~ [0-9] ]]; then
            printf '%s' "${p}"; return 0
        fi
    done
}

# ---- installation state: one line "<stage>=done" per finished stage ----------
state_done() { grep -qx "$1=done" "${UH_STATE_FILE}" 2>/dev/null; }
state_mark() { install -d -m 700 "${UH_STATE_DIR}"; echo "$1=done" >> "${UH_STATE_FILE}"; chmod 600 "${UH_STATE_FILE}"; }

pkg_installed() { dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep -q 'install ok installed'; }

wait_port() {  # wait_port <port> <seconds>
    local i
    for (( i = 0; i < $2; i += 2 )); do
        if (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null; then return 0; fi
        sleep 2
    done
    return 1
}

# ---- results table (checks and validation) ------------------------------------
N_OK=0; N_WARN=0; N_FAIL=0
res_ok()   { N_OK=$((N_OK + 1));     printf '  [%s OK %s] %-30s %s\n' "${C_GRN}" "${C_OFF}" "$1" "${2:-}"; }
res_warn() { N_WARN=$((N_WARN + 1)); printf '  [%sWARN%s] %-30s %s\n'  "${C_YEL}" "${C_OFF}" "$1" "${2:-}"; }
res_fail() { N_FAIL=$((N_FAIL + 1)); printf '  [%sFAIL%s] %-30s %s\n'  "${C_RED}" "${C_OFF}" "$1" "${2:-}"; }
res_summary() {  # prints the totals; returns 1 if something failed
    printf '\n  %d OK, %d warning(s), %d failure(s)\n' "${N_OK}" "${N_WARN}" "${N_FAIL}"
    (( N_FAIL == 0 ))
}

# Run a SQL statement as a login whose password is in a secret file, without
# showing it. sql_scalar <login> <secret file> <database> <statement>
sql_scalar() {
    local login="$1" file="$2" db="$3" stmt="$4"
    SQLCMDPASSWORD="$(cat "${file}")" "${SQLCMD}" -S localhost -U "${login}" -C -d "${db}" \
        -h -1 -W -b -l 15 -Q "SET NOCOUNT ON; ${stmt}" 2>/dev/null | head -n1 | tr -d '[:space:]'
}
