#!/usr/bin/env bash
# uHistorian PostgreSQL prototype: program started by a uhpg-* service  (26DEC2026)
# Usage (by systemd): service_run.sh pcinfo | calc | web | notif | watchdog | totalizer | rest | mqtt <InstanceID> | openweather <InstanceID>   (27DEC2026)
# The passwords are the credentials of the unit (LoadCredential): root keeps the
# files in /etc/uhistorian, they never appear in a unit file or a command line.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
CRED="${CREDENTIALS_DIRECTORY:?started by systemd only}"

export UHIST_DB_ENGINE=postgresql
export UHIST_DB_NAME="${UHIST_DB_NAME:-uhist_proto}"
export UHIST_DB_PASSWORD="$(cat "$CRED/db_service")"
export UHIST_LOG_DIR="${LOGS_DIRECTORY:-/tmp}"
export PYTHONPATH="$ROOT/BIN/Lib" PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1

# Secrets of an interface: credentials <category>_<name>, read by the program as
# UHIST_SECRETS_DIR/<category>/<name> (links in the runtime directory of the unit)
link_secrets() {
    local f
    export UHIST_SECRETS_DIR="${RUNTIME_DIRECTORY:?}"
    mkdir -p "$UHIST_SECRETS_DIR/$1"
    for f in "$CRED/$1"_*; do
        if [[ -e "$f" ]]; then ln -sfn "$f" "$UHIST_SECRETS_DIR/$1/${f##*/"$1"_}"; fi
    done
}

case "${1:-}" in
pcinfo) exec "$ROOT/BIN/venv/bin/python" "$ROOT/BIN/Interface/PCInfo/PCInfo.py" ;;
calc)   exec "$ROOT/BIN/venv/bin/python" "$ROOT/BIN/Main/Calc.py" ;;
notif|watchdog|backupalert)
    link_secrets pushover
    link_secrets telegram
    cd "$ROOT/BIN/Main"
    if [[ "$1" == notif ]]; then exec "$ROOT/BIN/venv/bin/python" Notif.py; fi
    if [[ "$1" == backupalert ]]; then exec "$ROOT/BIN/venv/bin/python" BackupAlert.py; fi
    exec "$ROOT/BIN/venv/bin/python" WatchDog.py
    ;;
totalizer)
    cd "$ROOT/BIN/Main"
    exec "$ROOT/BIN/venv/bin/python" Totalizer.py
    ;;
rest)
    export UHIST_DB_REST_USER=uhdb_rest
    export UHIST_DB_REST_PASSWORD="$(cat "$CRED/db_rest")"
    export UHIST_JWT_SECRET="$(cat "$CRED/jwt_secret")"
    cd "$ROOT/WEB/FLASK/REST"
    # Flask's own server, no HTTPS: local network only, as the web site
    exec "$ROOT/BIN/venv/bin/python" -m flask --app REST run --host 0.0.0.0 --port 3333
    ;;
web)
    # At boot the service can start before the network gave its address (DHCP). The
    # address would be missing from the allowed hosts and the site would answer
    # "400 Bad Request": wait for it, 60 s at most.  (27DEC2026)
    for _ in $(seq 60); do
        if hostname -I | grep -qE '([0-9]+\.){3}[0-9]+'; then break; fi
        sleep 1
    done
    export UHIST_UHDB_WEB="$(cat "$CRED/db_web")"
    export UHIST_DJANGO_SECRET_KEY="$(cat "$CRED/django_secret_key")"
    export UHIST_ALLOWED_HOSTS="localhost,127.0.0.1,$(hostname),$(hostname -I | tr ' ' ',')"
    export UHIST_LIB_DIR="$ROOT/BIN/Lib"
    export UHIST_CALCTEST="$ROOT/BIN/Main/CalcTest.py" UHIST_PYTHON="$ROOT/BIN/venv/bin/python"
    exec "$ROOT/WEB/venv/bin/python" "$ROOT/WEB/UHist/manage.py" runserver 0.0.0.0:8000 --insecure --noreload
    ;;
mqtt)
    link_secrets mqtt             # broker passwords
    cd "$ROOT/BIN/Interface/MQTT"
    exec "$ROOT/BIN/venv/bin/python" uhMQTTInterface.py -v "${2:?InstanceID missing}"
    ;;
openweather)
    link_secrets openweather      # API key
    cd "$ROOT/BIN/Interface/OpenWeather"
    exec "$ROOT/BIN/venv/bin/python" OpenWeather.py -v "${2:?InstanceID missing}"
    ;;
*) echo "Usage: service_run.sh pcinfo | calc | web | notif | watchdog | totalizer | rest | mqtt <ID> | openweather <ID>" >&2; exit 2 ;;
esac
