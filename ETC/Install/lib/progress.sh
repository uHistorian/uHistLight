# shellcheck shell=bash
#
# lib/progress.sh - One line per stage on the screen, every detail in the log.
# Sourced by install.sh, after lib/common.sh.
#
# Modified by     Date         Comments
# M. Daigle       26DEC2026    First version.
# M. Daigle       29DEC2026    Number of stages in STAGE_TOTAL (used by update.sh).

STAGE_PID=""
STAGE_TOTAL="${STAGE_TOTAL:-7}"
STAGE_RC=0

fmt_time() {
    if (( $1 < 60 )); then printf '%d s' "$1"; else printf '%d min %02d s' $(( $1 / 60 )) $(( $1 % 60 )); fi
}

no_color() { sed -E 's/\x1b\[[0-9;]*m//g'; }

say() {  # to the screen, and without colours to the log
    printf '%s\n' "$*"
    printf '%s\n' "$*" | no_color >> "${UH_LOG}"
}

stage_log() { tail -n "+$(( $1 + 1 ))" "${UH_LOG}" | no_color; }   # stage_log <lines before the stage>

current_step() {  # last title printed by the running script
    stage_log "$1" | grep -E '^(==>|\[INFO\]|== )' | tail -n 1 \
        | sed -E 's/^(==>|\[INFO\]|==)[[:space:]]*//; s/^\[[0-9]+\] //; s/[[:space:]]*(==|\.\.\.)$//' || true
}

stop_stage() {
    trap - INT TERM
    [[ -n "${STAGE_PID}" ]] && kill -TERM -- "-${STAGE_PID}" 2>/dev/null
    printf '\n'
    say "Interrupted. To continue later:  sudo ${UH_ROOT}/ETC/Install/install.sh"
    exit 130
}

# run_stage <number> <title> <function>: puts the exit status of the function in STAGE_RC.
# Must not be called in an "if" or with "||": bash would then ignore "set -e" in it.
run_stage() {
    local n="$1" title="$2" fn="$3" label before start=${SECONDS} rc tty=0 cols step line
    label="$(printf '%d/%d  %-32s' "${n}" "${STAGE_TOTAL}" "${title}")"
    printf '\n== Stage %d of %d: %s (%s) ==\n' "${n}" "${STAGE_TOTAL}" "${title}" "$(date '+%H:%M:%S')" >> "${UH_LOG}"
    before="$(wc -l < "${UH_LOG}")"

    if (( VERBOSE )); then
        printf '\n%s== %s ==%s\n' "${C_BLU}" "${label}" "${C_OFF}"
        set +e
        ( set -e; "${fn}" ) 2>&1 < /dev/null | tee -a "${UH_LOG}"
        rc=${PIPESTATUS[0]}
        set -e
    else
        [[ -t 1 ]] && tty=1
        # Own process group, so that Ctrl-C can stop the stage and everything it started.
        set -m
        ( set -e; "${fn}" ) >> "${UH_LOG}" 2>&1 < /dev/null &
        STAGE_PID=$!
        set +m
        trap stop_stage INT TERM
        while kill -0 "${STAGE_PID}" 2>/dev/null; do
            if (( tty )); then
                cols="$(tput cols 2>/dev/null || echo 80)"
                step="$(current_step "${before}")"
                line="  [ .. ] ${label} $(fmt_time $(( SECONDS - start )))${step:+  ${step}}"
                printf '\r\033[K%s' "${line:0:cols-1}"
            fi
            sleep 1 || true
        done
        set +e; wait "${STAGE_PID}"; rc=$?; set -e
        trap - INT TERM
        STAGE_PID=""
        (( tty )) && printf '\r\033[K'
    fi

    if (( rc == 0 )); then say "  [${C_GRN} OK ${C_OFF}] ${label} $(fmt_time $(( SECONDS - start )))"
    else say "  [${C_RED}FAIL${C_OFF}] ${label} $(fmt_time $(( SECONDS - start )))"; fi
    (( VERBOSE )) || stage_details "${before}" "${rc}"
    STAGE_RC=${rc}
}

# What deserves to be seen: the warnings of the checks, and the cause of a failure.
stage_details() {  # stage_details <lines before the stage> <status>
    local found
    found="$(stage_log "$1" | grep -E '^  \[(WARN|FAIL)\]' | grep -Ev '^  \[FAIL\] [0-9]\/[0-9] ' || true)"
    if [[ -n "${found}" ]]; then printf '%s\n' "${found}" | sed 's/^/       /'; fi
    if (( $2 != 0 )); then
        if ! grep -q '\[FAIL\]' <<<"${found}"; then
            printf '\n  Last lines of the log:\n'
            stage_log "$1" | grep -v '^[[:space:]]*$' | grep -Ev '^  \[FAIL\] [0-9]\/[0-9] ' | tail -n 15 | sed 's/^/    /' || true
        fi
    fi
}
