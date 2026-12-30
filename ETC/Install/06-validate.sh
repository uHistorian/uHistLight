#!/usr/bin/env bash
#
# 06-validate.sh - Validates an installed uHistorian system and (optionally) starts it.
#
# Checks, one line each: SQL Server and its Agent, the four SQL accounts, the
# nightly backup job, the secret files and who may read them, the uh* services,
# the web site (HTTP), the REST service (HTTPS, with the certificate) and the
# certificate itself. Passwords are read from their files and never printed.
# Exit status 1 if something FAILS (warnings do not change it).
#
# Modified by     Date         Comments
# M. Daigle       23DEC2026    First version.
#
# Usage:  sudo ./06-validate.sh [--start]
#   --start   Start the services in the right order first (used by install.sh)

set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "${HERE}/lib/common.sh"

START=0
for a in "$@"; do
    case "${a}" in
        --start) START=1 ;;
        -h|--help) sed -n '2,/^set -/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "Unknown option: ${a}" ;;
    esac
done
[[ ${EUID} -eq 0 ]] || die "Run as root (sudo)."

# Services of the system, in the order they are started (the watchdog last).
SERVICES=(uhcalc uhtotalizer uhnotif uhwatchdog uhpcinfo)
WEB_USER="www-data"
CRT="/etc/ssl/uhistorian/uhistorian.crt"

# --------------------------------------------------------------------------
if (( START )); then
    info "Starting the system"
    systemctl start mssql-server apache2 || true
    for s in "${SERVICES[@]}"; do systemctl start "${s}.service" 2>/dev/null || true; done
    sleep 5
fi

echo "Validation of the installation"
echo

# --- SQL Server ------------------------------------------------------------------
if systemctl is-active --quiet mssql-server; then res_ok "SQL Server service" "running"
else res_fail "SQL Server service" "not running: sudo journalctl -u mssql-server -n 30"; fi

SA_FILE="${UH_SECRETS}/sys/sa"
if [[ -s "${SA_FILE}" ]]; then
    n="$(sql_scalar sa "${SA_FILE}" master "SELECT COUNT(*) FROM sys.databases WHERE name = N'UHIST'")"
    if [[ "${n}" == "1" ]]; then res_ok "Database UHIST" "present"; else res_fail "Database UHIST" "not found"; fi
    n="$(sql_scalar sa "${SA_FILE}" master "SELECT COUNT(*) FROM sys.dm_server_services WHERE servicename LIKE N'SQL Server Agent%' AND status_desc = N'Running'")"
    if [[ "${n}" == "1" ]]; then res_ok "SQL Server Agent" "running"
    else res_warn "SQL Server Agent" "not running: the nightly backup will not run"; fi
    n="$(sql_scalar sa "${SA_FILE}" msdb "SELECT COUNT(*) FROM dbo.sysjobs WHERE name = N'SC_Database_Maintenance' AND enabled = 1")"
    if [[ "${n}" == "1" ]]; then res_ok "Nightly backup job" "SC_Database_Maintenance enabled"
    else res_warn "Nightly backup job" "SC_Database_Maintenance not found or disabled"; fi
else
    res_warn "SQL administrator file" "${SA_FILE} not found (system not installed by install.sh?)"
fi

for login in uhdb_admin uhdb_web uhdb_rest uhdb_service; do
    f="${UH_SECRETS}/sql/${login}"; [[ -s "${f}" ]] || f="${UH_SECRETS}/web/${login}"
    if [[ ! -s "${f}" ]]; then res_fail "SQL account ${login}" "password file not found"; continue; fi
    n="$(sql_scalar "${login}" "${f}" UHIST "SELECT COUNT(*) FROM sys.tables")"
    if [[ "${n}" =~ ^[0-9]+$ && "${n}" -gt 0 ]]; then res_ok "SQL account ${login}" "connects, ${n} tables visible"
    else res_fail "SQL account ${login}" "cannot connect to UHIST (login or password)"; fi
done

# --- secrets: who may read what ---------------------------------------------------------
as_web() { runuser -u "${WEB_USER}" -- "$@" 2>/dev/null; }
if id "${WEB_USER}" >/dev/null 2>&1; then
    for f in sql/uhdb_admin sys/sa; do
        if [[ ! -e "${UH_SECRETS}/${f}" ]]; then res_warn "Secret ${f}" "file not found"
        elif as_web test -r "${UH_SECRETS}/${f}"; then
            res_fail "Secret ${f}" "readable by ${WEB_USER}: it must be root:root, mode 600"
        else res_ok "Secret ${f}" "not readable by the web user"; fi
    done
    for f in sql/uhdb_web sql/uhdb_rest rest/jwt_secret web/django_secret_key; do
        if [[ ! -e "${UH_SECRETS}/${f}" ]]; then res_fail "Secret ${f}" "file not found: ${UH_SECRETS}/${f}"
        elif as_web test -r "${UH_SECRETS}/${f}"; then res_ok "Secret ${f}" "readable by the web user"
        else res_fail "Secret ${f}" "not readable by ${WEB_USER} (group uhsecrets, mode 640)"; fi
    done
else
    res_fail "Web user" "${WEB_USER} does not exist (Apache not installed?)"
fi

# --- services --------------------------------------------------------------------------------
for s in "${SERVICES[@]}"; do
    if [[ ! -f "/etc/systemd/system/${s}.service" ]]; then res_fail "Service ${s}" "not installed"; continue; fi
    state=""; for _ in 1 2 3 4 5 6 7 8; do
        state="$(systemctl is-active "${s}.service" 2>/dev/null)"
        [[ "${state}" == "active" ]] && break
        [[ "${state}" == "activating" ]] || break
        sleep 2
    done
    if [[ "${state}" == "active" ]]; then res_ok "Service ${s}" "running"
    else res_fail "Service ${s}" "${state:-unknown}: sudo journalctl -u ${s} -n 30"; fi
done

# --- web site and REST service -------------------------------------------------------------------
if systemctl is-active --quiet apache2; then res_ok "Apache" "running"
else res_fail "Apache" "not running: sudo journalctl -u apache2 -n 30"; fi

code="$(curl -s -m 20 -o /dev/null -w '%{http_code}' http://127.0.0.1/ 2>/dev/null || true)"
case "${code}" in
    2??|3??) res_ok "Web site (port 80)" "HTTP ${code}" ;;
    *) res_fail "Web site (port 80)" "HTTP ${code:-none}: sudo tail -n 30 /var/log/apache2/uhistorian_error.log" ;;
esac

if [[ -s "${CRT}" ]]; then
    code="$(curl -s -m 20 --cacert "${CRT}" -o /dev/null -w '%{http_code}' \
        -H 'Content-Type: application/json' -d '{"username":"__uh_probe__","password":"x"}' \
        https://localhost/login 2>/dev/null || true)"
    case "${code}" in
        401) res_ok "REST service (HTTPS)" "answers; certificate, key and database are good" ;;
        500) res_fail "REST service (HTTPS)" "HTTP 500: sudo tail -n 30 /var/log/apache2/uhrest_error.log" ;;
        *)   res_fail "REST service (HTTPS)" "HTTP ${code:-none}: sudo tail -n 30 /var/log/apache2/uhrest_error.log" ;;
    esac
    if openssl x509 -in "${CRT}" -noout -checkend $((30 * 86400)) >/dev/null 2>&1; then
        res_ok "Certificate" "valid for more than 30 days"
    else res_warn "Certificate" "expires within 30 days or is invalid"; fi
    ip="$(hostname -I 2>/dev/null | awk '{print $1}')"
    if [[ -n "${ip}" ]] && openssl x509 -in "${CRT}" -noout -ext subjectAltName 2>/dev/null | grep -q "IP Address:${ip}\b"; then
        res_ok "Certificate address" "contains ${ip}"
    else res_warn "Certificate address" "${ip:-no address} is not in the certificate: the iPhone cannot use it (sudo ./generate_cert.sh --force)"; fi
else
    res_fail "Certificate" "${CRT} not found"
fi

res_summary
rc=$?
if (( rc == 0 )); then
    ip="$(hostname -I 2>/dev/null | awk '{print $1}')"
    printf '\n  The system is ready.  Web site: http://%s/   REST (iPhone): https://%s/\n' "${ip}" "${ip}"
fi
exit "${rc}"
