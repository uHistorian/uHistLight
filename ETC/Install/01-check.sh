#!/usr/bin/env bash
#
# 01-check.sh - Pre-check of the computer. Changes NOTHING.
#
# Verifies that the computer can host uHistorian: Ubuntu version, memory, disk
# space, clock, free ports 80/443/1433 and access to the sites the installer
# downloads from. Prints one line per check; exit status 1 if one FAILS
# (warnings do not stop the installation).
#
# Modified by     Date         Comments
# M. Daigle       23DEC2026    First version.
# M. Daigle       24DEC2026    Report a missing curl and the real curl error instead of a generic message.
# M. Daigle       26DEC2026    Memory warning below 3500 MB (a 4 GB computer reports about 3800).
#
# Usage: sudo ./01-check.sh        (also run by install.sh, stage 1)

set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "${HERE}/lib/common.sh"

MIN_RAM_MB=2000; WARN_RAM_MB=3500
MIN_DISK_MB=8000; WARN_DISK_MB=15000

echo "Pre-check of this computer (nothing is changed)"
echo

# --- system ---------------------------------------------------------------
if [[ ${EUID} -eq 0 ]]; then res_ok "Administrator rights" "running as root"
else res_fail "Administrator rights" "run with sudo:  sudo ./install.sh"; fi

# shellcheck disable=SC1091
. /etc/os-release 2>/dev/null || true
if [[ "${ID:-}" == "ubuntu" && "${VERSION_ID:-}" == "24.04" ]]; then res_ok "Ubuntu version" "${PRETTY_NAME}"
else res_fail "Ubuntu version" "Ubuntu 24.04 LTS is required (found: ${PRETTY_NAME:-unknown})"; fi

if [[ "$(uname -m)" == "x86_64" ]]; then res_ok "Processor" "x86-64"
else res_fail "Processor" "a 64-bit x86 computer is required (found: $(uname -m))"; fi

if [[ -d /run/systemd/system ]]; then res_ok "systemd" "present"
else res_fail "systemd" "not running (containers are not supported)"; fi

mem_mb=$(awk '/MemTotal/ {printf "%d", $2/1024}' /proc/meminfo)
if   (( mem_mb < MIN_RAM_MB ));  then res_fail "Memory" "${mem_mb} MB: SQL Server needs at least ${MIN_RAM_MB} MB (add memory to the virtual machine)"
elif (( mem_mb < WARN_RAM_MB )); then res_warn "Memory" "${mem_mb} MB: enough to start, but ${WARN_RAM_MB} MB or more is advised (4 GB computer)"
else res_ok "Memory" "${mem_mb} MB"; fi

disk_target="${UH_ROOT}"; [[ -d "${disk_target}" ]] || disk_target="/"
disk_mb=$(df -Pm "${disk_target}" | awk 'NR==2 {print $4}')
if   (( disk_mb < MIN_DISK_MB ));  then res_fail "Disk space" "${disk_mb} MB free: at least ${MIN_DISK_MB} MB are needed"
elif (( disk_mb < WARN_DISK_MB )); then res_warn "Disk space" "${disk_mb} MB free: ${WARN_DISK_MB} MB or more is advised (data grows over time)"
else res_ok "Disk space" "${disk_mb} MB free"; fi

# --- time -------------------------------------------------------------------
if [[ "$(timedatectl show -p NTPSynchronized --value 2>/dev/null)" == "yes" ]]; then res_ok "Clock" "synchronised"
else res_warn "Clock" "not synchronised: timestamps may be wrong (sudo timedatectl set-ntp true)"; fi
tz="$(timedatectl show -p Timezone --value 2>/dev/null)"
if [[ "${tz}" == "Etc/UTC" || "${tz}" == "UTC" || -z "${tz}" ]]; then
    res_warn "Time zone" "${tz:-unknown}: set yours (sudo timedatectl set-timezone America/Toronto)"
else res_ok "Time zone" "${tz}"; fi

# --- network identity ---------------------------------------------------------
host="$(hostname -s 2>/dev/null)"
ip="$(hostname -I 2>/dev/null | awk '{print $1}')"
if [[ -z "${host}" || "${host}" == "localhost" ]]; then res_fail "Host name" "set a real name (sudo hostnamectl set-hostname uhist-srv01)"
else res_ok "Host name" "${host}"; fi
if [[ -n "${ip}" ]]; then res_ok "Network address" "${ip}"
else res_fail "Network address" "no IPv4 address: connect the computer to the network"; fi

# --- ports ------------------------------------------------------------------------
check_port() {  # check_port <port> <expected program> <purpose>
    local port="$1" want="$2" what="$3" owner
    owner="$(ss -H -ltnp "sport = :${port}" 2>/dev/null | grep -o 'users:(("[^"]*"' | head -n1 | cut -d'"' -f2)"
    if [[ -z "${owner}" ]] && ss -H -ltn "sport = :${port}" 2>/dev/null | grep -q .; then owner="another program"; fi
    if [[ -z "${owner}" ]]; then res_ok "Port ${port} (${what})" "free"
    elif [[ "${owner}" == "${want}" ]]; then res_warn "Port ${port} (${what})" "already used by ${want} (an earlier installation?)"
    else res_fail "Port ${port} (${what})" "used by ${owner}: stop it first"; fi
}
check_port 80 apache2 "web site"
check_port 443 apache2 "REST service"
check_port 1433 sqlservr "SQL Server"

# --- other installations ---------------------------------------------------------------
if lsof_out="$(fuser /var/lib/dpkg/lock-frontend 2>/dev/null)" && [[ -n "${lsof_out}" ]]; then
    res_warn "Package manager" "busy (an update is running): wait a few minutes"
else res_ok "Package manager" "free"; fi
if state_done s7; then res_warn "Existing installation" "this computer is already installed (see: sudo ./install.sh validate)"
elif [[ -f "${UH_STATE_FILE}" ]]; then res_ok "Existing installation" "an unfinished installation will be resumed"
elif pkg_installed mssql-server || [[ -d "${UH_ROOT}/BIN/Main" ]]; then res_warn "Existing installation" "SQL Server or ${UH_ROOT} already present: the installer only creates new systems"
else res_ok "Existing installation" "none"; fi

# --- internet access ------------------------------------------------------------------
if ! command -v curl >/dev/null 2>&1; then
    res_fail "curl" "not installed (needed to test the Internet access): sudo apt install curl   (install.sh does it for you)"
else
    for site in packages.microsoft.com github.com pypi.org archive.ubuntu.com; do
        err="$(curl -sS -m 10 -o /dev/null -I "https://${site}" 2>&1)" && rc=0 || rc=$?
        if (( rc == 0 )); then res_ok "Access to ${site}" "reachable"
        else res_fail "Access to ${site}" "cannot connect (curl: ${err:-error ${rc}}). Check the Internet access, DNS, proxy or firewall"; fi
    done
fi

res_summary
