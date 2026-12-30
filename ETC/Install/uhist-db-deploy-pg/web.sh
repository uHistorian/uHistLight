#!/usr/bin/env bash
# uHistorian PostgreSQL prototype: the web site of this working copy  (26DEC2026)
# 29DEC2026: "tables" (new tables and accounts only), used by update.sh
#   bash web.sh setup        packages, tables and account (once, can be run again)
#   bash web.sh user         create a user of the site
#   bash web.sh run          test server on port 8000 (Ctrl+C to stop)
# Database: uhist_proto, or UHIST_DB_NAME. The Apache / SQL Server site is not touched.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../../.." && pwd)"
VENV="$ROOT/WEB/venv"              # web packages, apart from those of the services
DB="${UHIST_DB_NAME:-uhist_proto}"
[[ $EUID -ne 0 || "${1:-}" == tables ]] || { echo "Run without sudo: the script calls it when needed." >&2; exit 1; }
pg() { (cd /tmp && sudo -u postgres psql -X -q -v ON_ERROR_STOP=1 -d "$DB" "$@"); }

manage() {
    UHIST_DB_ENGINE=postgresql UHIST_DB_NAME="$DB" \
    UHIST_UHDB_WEB="$(sudo cat /etc/uhistorian/pgsql/uhdb_web)" \
    UHIST_DJANGO_SECRET_KEY="$(sudo cat /etc/uhistorian/web/django_secret_key)" \
    UHIST_ALLOWED_HOSTS="localhost,127.0.0.1,$(hostname),$(hostname -I | tr ' ' ',')" \
    UHIST_LIB_DIR="$ROOT/BIN/Lib" PYTHONPATH="$ROOT/BIN/Lib" PYTHONDONTWRITEBYTECODE=1 \
    UHIST_CALCTEST="$ROOT/BIN/Main/CalcTest.py" UHIST_PYTHON="$ROOT/BIN/venv/bin/python" UHIST_LOG_DIR=/tmp \
    UHIST_DB_PASSWORD="$(sudo cat /etc/uhistorian/pgsql/uhdb_service)" \
    "$VENV/bin/python" "$ROOT/WEB/UHist/manage.py" "$@"
}

add_tables() {      # only what is missing
    if [[ "$(pg -tAc "SELECT to_regclass('public.scadmin_scuser') IS NULL")" == t ]]; then
        cat "$HERE/sql/07_web_tables.sql" "$HERE/sql/08_web_data.sql" | pg --single-transaction
        echo "Web tables added to $DB."
    else
        echo "Web tables already in $DB: kept."
    fi
    if [[ "$(pg -tAc "SELECT to_regclass('public.dataview') IS NULL")" == t ]]; then
        pg --single-transaction < "$HERE/sql/09_dataview.sql" >/dev/null
        echo "Display tables added to $DB."
    fi
    if [[ "$(pg -tAc "SELECT to_regclass('public.eventviewer') IS NULL")" == t ]]; then
        pg --single-transaction < "$HERE/sql/09_messages_events.sql" >/dev/null
        echo "Message and event tables added to $DB."
    fi
    if [[ "$(pg -tAc "SELECT to_regclass('public.configemail') IS NULL")" == t ]]; then
        pg --single-transaction < "$HERE/sql/10_notifications_parameters.sql" >/dev/null
        echo "Notification and parameter tables added to $DB."
    fi
    if [[ "$(pg -tAc "SELECT to_regclass('public.datasourceinstance') IS NULL")" == t ]]; then
        pg --single-transaction < "$HERE/sql/11_mqtt.sql" >/dev/null
        echo "MQTT tables added to $DB."
    fi
    if [[ "$(pg -tAc "SELECT to_regclass('public.textlib') IS NULL")" == t ]]; then
        pg --single-transaction < "$HERE/sql/12_watchdog_totalizer.sql" >/dev/null
        echo "WatchDog and Totalizer objects added to $DB."
    fi
    if [[ "$(pg -tAc "SELECT to_regclass('public.vwtaggrouptag_rest') IS NULL")" == t ]]; then
        pg --single-transaction < "$HERE/sql/13_rest.sql" >/dev/null
        echo "REST API view added to $DB."
    fi
}

add_accounts() {
    # both accounts: the new tables must be readable by the services too
    sudo bash "$HERE/add_service_account.sh" "$DB"
    sudo bash "$HERE/add_web_account.sh" "$DB"
    sudo bash "$HERE/add_rest_account.sh" "$DB"
}

case "${1:-}" in
setup)
    [[ -x "$ROOT/BIN/venv/bin/python" ]] || { echo "Run setup_pi.sh first." >&2; exit 1; }
    [[ -x "$VENV/bin/python" ]] || python3.12 -m venv "$VENV"
    "$VENV/bin/python" -m pip install -q -r "$ROOT/WEB/requirements-pg.txt"
    add_tables
    "$ROOT/BIN/venv/bin/python" -m pip install -q -r "$ROOT/WEB/requirements-rest-pg.txt"
    add_accounts
    ;;
tables)     # used by update.sh, which runs as root
    add_tables
    add_accounts
    ;;
user)
    manage createsuperuser
    ;;
admin)      # used by install_pi.sh: password in DJANGO_SUPERUSER_PASSWORD
    [[ "${2:-}" =~ ^[A-Za-z0-9_.@-]+$ && -n "${DJANGO_SUPERUSER_PASSWORD:-}" ]] || { echo "Name or password missing." >&2; exit 1; }
    if [[ "$(pg -tAc "SELECT 1 FROM scadmin_scuser WHERE username='$2'")" == 1 ]]; then
        echo "User $2 already there: kept."
    else
        manage createsuperuser --noinput --username "$2" --email ""
    fi
    ;;
run)
    echo "Open http://$(hostname -I | awk '{print $1}'):8000/ in a browser. Test server, Ctrl+C to stop."
    manage runserver 0.0.0.0:8000 --insecure
    ;;
*)
    echo "Usage: bash web.sh setup | tables | user | run" >&2; exit 1
    ;;
esac
