#!/usr/bin/env bash
# uHistorian PostgreSQL prototype: systemd services  (26DEC2026)
#   sudo bash services.sh install    create, enable and (re)start the services
#   sudo bash services.sh remove     stop and delete them (data is kept)
#        bash services.sh status     state of the services
# Services: uhpg-pcinfo, uhpg-calc, uhpg-web, uhpg-notif, uhpg-watchdog, uhpg-totalizer,
# uhpg-rest (REST API, port 3333).
# The uh* services of a SQL Server installation are not touched.
# Run setup_pi.sh and "web.sh setup" first.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../../.." && pwd)"
UNIT_DIR="${UHIST_UNIT_DIR:-/etc/systemd/system}"
SERVICES=(pcinfo calc web notif watchdog totalizer rest)      # notif: Notification  (27DEC2026)
# once apache.sh is installed, Apache serves the web site and the REST API over HTTPS
APACHE=0
if [[ -e /etc/apache2/sites-enabled/uhistorian-pi.conf ]]; then
    APACHE=1
    SERVICES=(pcinfo calc notif watchdog totalizer)
fi
UNITS=("${SERVICES[@]/#/uhpg-}")

need_root() { [[ $EUID -eq 0 ]] || { echo "Run with sudo." >&2; exit 1; }; }

render_unit() {       # $1 = one of SERVICES, $2 = user
    local extra=""
    if [[ "$1" == web ]]; then
        extra=$'LoadCredential=db_web:/etc/uhistorian/pgsql/uhdb_web\n'
        extra+=$'LoadCredential=django_secret_key:/etc/uhistorian/web/django_secret_key\n'
    fi
    if [[ "$1" == notif || "$1" == watchdog ]]; then     # the programs which send messages
        # tokens of Pushover and Telegram, if they were saved; run this again after adding one
        local c
        for c in pushover telegram; do
            [[ -d /etc/uhistorian/$c ]] && extra+="LoadCredential=$c:/etc/uhistorian/$c"$'\n'
        done
        extra+="RuntimeDirectory=uhpg-$1"$'\n'
        # they send what the pages contain, and Notification runs "Exec. at start / end":
        # no way to get root from there
        extra+=$'NoNewPrivileges=true\n'
    fi
    if [[ "$1" == rest ]]; then
        extra+=$'LoadCredential=db_rest:/etc/uhistorian/pgsql/uhdb_rest\n'
        extra+=$'LoadCredential=jwt_secret:/etc/uhistorian/rest/jwt_secret\n'
        extra+=$'NoNewPrivileges=true\n'
    fi
    cat <<UNIT
[Unit]
Description=uHistorian PostgreSQL prototype: $1
After=network-online.target postgresql.service
Wants=network-online.target postgresql.service
StartLimitIntervalSec=300
StartLimitBurst=10

[Service]
Type=simple
User=$2
LogsDirectory=uhist-pg
LoadCredential=db_service:/etc/uhistorian/pgsql/uhdb_service
${extra}ExecStart=/usr/bin/bash $HERE/service_run.sh $1
Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
UNIT
}

case "${1:-}" in
install)
    need_root
    USER_NAME="${SUDO_USER:-}"
    [[ -n "$USER_NAME" && "$USER_NAME" != root ]] \
        || { echo "Run with sudo from the account that owns $ROOT." >&2; exit 1; }
    [[ "$HERE" != *" "* ]] || { echo "The path must not contain spaces: $HERE" >&2; exit 1; }
    for f in "$ROOT/BIN/venv/bin/python" "$ROOT/WEB/venv/bin/python" \
             /etc/uhistorian/pgsql/uhdb_service /etc/uhistorian/pgsql/uhdb_web \
             /etc/uhistorian/web/django_secret_key \
             /etc/uhistorian/pgsql/uhdb_rest /etc/uhistorian/rest/jwt_secret; do
        [[ -e "$f" ]] || { echo "Missing $f: run setup_pi.sh, then web.sh setup." >&2; exit 1; }
    done
    # a program started by hand would run twice (or hold port 8000)
    systemctl stop "${UNITS[@]}" 2>/dev/null || true
    if pgrep -f "$ROOT/(BIN/Main/Calc|BIN/Interface/PCInfo/PCInfo|WEB/UHist/manage)\.py" >/dev/null; then
        echo "Stop the programs started by hand first (Ctrl+C in their sessions)." >&2; exit 1
    fi
    for s in "${SERVICES[@]}"; do
        render_unit "$s" "$USER_NAME" > "$UNIT_DIR/uhpg-$s.service"
        chmod 644 "$UNIT_DIR/uhpg-$s.service"
    done
    # section "Services uHistorian", once interfaces.sh has installed it
    if [[ -f /etc/uhistorian/services/uhist-services.list ]]; then
        install -o root -g root -m 644 "$HERE/uhist-services.list" /etc/uhistorian/services/uhist-services.list
        if (( APACHE )); then sed -i '/^uhpg-rest$/d' /etc/uhistorian/services/uhist-services.list; fi
    fi
    systemctl daemon-reload
    # nightly backup, once installed: new version of the script, tokens of the messages
    if [[ -e "$UNIT_DIR/uhist-backup.timer" ]]; then bash "$HERE/backup.sh" install >/dev/null; fi
    systemctl enable --quiet "${UNITS[@]}"
    systemctl restart "${UNITS[@]}"
    sleep 5
    bash "$0" status
    if (( APACHE )); then bash "$HERE/apache.sh" refresh; exit; fi
    echo "Web site: http://$(hostname -I | awk '{print $1}'):8000/"
    ;;
remove)
    need_root
    systemctl disable --now "${UNITS[@]}" 2>/dev/null || true
    for u in "${UNITS[@]}"; do rm -f "$UNIT_DIR/$u.service"; done
    systemctl daemon-reload
    echo "Services removed. The database is unchanged."
    ;;
status)
    for u in "${UNITS[@]}"; do
        if [[ ! -f "$UNIT_DIR/$u.service" ]]; then
            printf '%-14s not installed\n' "$u"; continue
        fi
        printf '%-14s %s, %s at boot\n' "$u" "$(systemctl is-active "$u" || true)" \
               "$(systemctl is-enabled "$u" || true)"
    done
    if (( APACHE )); then
        printf '%-14s %s, %s at boot (web site and REST API)\n' apache2 \
               "$(systemctl is-active apache2 || true)" "$(systemctl is-enabled apache2 || true)"
    fi
    ;;
*)
    echo "Usage: services.sh install | remove | status" >&2; exit 1
    ;;
esac
