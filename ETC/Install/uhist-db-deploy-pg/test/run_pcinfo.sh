#!/usr/bin/env bash
# Run the PCInfo service of THIS working copy against the PostgreSQL prototype  (26DEC2026)
# The SQL Server service uhpcinfo is not touched. Usage: ./run_pcinfo.sh [database]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
PYTHON="${UHIST_PYTHON:-$ROOT/BIN/venv/bin/python}"
[[ -x "$PYTHON" ]] || PYTHON=/UHist/BIN/venv/bin/python
export UHIST_DB_ENGINE=postgresql
export UHIST_DB_NAME="${1:-uhist_proto}"
export UHIST_DB_PASSWORD="${UHIST_DB_PASSWORD:-$(sudo cat /etc/uhistorian/pgsql/uhdb_service)}"
export UHIST_LOG_DIR=/tmp                 # keep the log files away from /UHist/LOG
export PYTHONPATH="$ROOT/BIN/Lib"         # libraries of this copy, not those of /UHist
export PYTHONDONTWRITEBYTECODE=1
exec "$PYTHON" "$ROOT/BIN/Interface/PCInfo/PCInfo.py" -v
