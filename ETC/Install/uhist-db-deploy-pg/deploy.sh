#!/usr/bin/env bash
# uHistorian PostgreSQL prototype deployment  (26DEC2026)
# Creates a NEW database (default: uhist_proto) and refuses to touch an existing one.
# Usage: ./deploy.sh [database]      (needs sudo to run commands as the postgres user)
set -euo pipefail
DB="${1:-uhist_proto}"
HERE="$(cd "$(dirname "$0")" && pwd)"
pg() { (cd /tmp && sudo -u postgres "$@"); }

[[ "$DB" =~ ^[a-z][a-z0-9_]*$ ]] || { echo "Invalid database name: $DB" >&2; exit 1; }
if pg psql -XtAc "SELECT 1 FROM pg_database WHERE datname='$DB'" | grep -q 1; then
    echo "Database $DB already exists. Nothing done." >&2; exit 1
fi
pg createdb "$DB"
cat "$HERE"/sql/[0-9][0-9]_*.sql | pg psql -X -q -v ON_ERROR_STOP=1 --single-transaction -d "$DB" >/dev/null
echo "Database $DB created. Test with:"
echo "  sudo -u postgres psql -X -q -d $DB < $HERE/test/test_archiving.sql"
