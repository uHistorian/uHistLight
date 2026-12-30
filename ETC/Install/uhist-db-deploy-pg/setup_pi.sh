#!/usr/bin/env bash
# uHistorian PostgreSQL prototype: prepare a Raspberry Pi for the trial  (26DEC2026)
# Ubuntu Server 24.04 LTS 64-bit. Run as your own user: bash setup_pi.sh
# Installs the packages, the Python venv (BIN/venv of this copy), the database
# uhist_proto and the service account, then runs the checks. Can be run again.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../../.." && pwd)"
VENV="$ROOT/BIN/venv"
step() { printf '\n=== %s\n' "$*"; }

[[ $EUID -ne 0 ]] || { echo "Run without sudo: the script calls it when needed." >&2; exit 1; }

step "Machine"
. /etc/os-release
echo "$PRETTY_NAME, $(uname -m), $(awk '/MemTotal/ {printf "%.1f GB of RAM", $2/1048576}' /proc/meminfo)"
[[ "$VERSION_ID" == 24.04 ]] || { echo "Ubuntu 24.04 is required (Python 3.12)." >&2; exit 1; }

step "System packages"
sudo apt-get update -q
sudo apt-get install -y -q python3.12-venv python3.12-dev build-essential \
    unixodbc unixodbc-dev odbc-postgresql postgresql openssl
sudo systemctl start postgresql 2>/dev/null || sudo service postgresql start

step "Python environment: $VENV"
[[ -x "$VENV/bin/python" ]] || python3.12 -m venv "$VENV"
"$VENV/bin/python" -m pip install -q --upgrade pip
"$VENV/bin/python" -m pip install -q -r "$ROOT/ETC/Install/uhist-deploy/requirements.lock"
echo "$("$VENV/bin/python" -m pip list 2>/dev/null | tail -n +3 | wc -l) Python packages installed."

step "Database uhist_proto"
if [[ "$(cd /tmp && sudo -u postgres psql -X -tAc "SELECT 1 FROM pg_database WHERE datname='uhist_proto'")" == 1 ]]; then
    echo "Already there: kept."
    NEW_DB=0
else
    NEW_DB=1
    bash "$HERE/deploy.sh"
fi
sudo bash "$HERE/add_service_account.sh"

step "Checks"
"$VENV/bin/python" -B "$HERE/test/test_rows.py"
# this one adds test tags (then removes them): not on a database in service
if (( NEW_DB )); then
    (cd /tmp && sudo -u postgres psql -X -q -v ON_ERROR_STOP=1 -d uhist_proto) < "$HERE/test/test_archiving.sql" | tail -n 1
fi

step "Done"
echo "Next: bash $HERE/test/run_pcinfo.sh   then   bash $HERE/test/run_calc.sh"
