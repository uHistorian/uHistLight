#!/usr/bin/env bash
# uHistorian PostgreSQL prototype: Apache and HTTPS on the Raspberry Pi  (27DEC2026)
#   sudo bash apache.sh install [--alt NAME]...   web site and REST API on port 443
#        --alt: other name or address of this Pi (VPN...), kept for the next time
#   sudo bash apache.sh cert                      new certificate (before it expires, or
#                                                 after a change of address)
#   sudo bash apache.sh refresh                   after an update (done by services.sh)
#   sudo bash apache.sh remove                    back to ports 8000 and 3333, no HTTPS
# Replaces the services uhpg-web and uhpg-rest, only once Apache answers. The certificate
# is self-signed: install /etc/ssl/uhistorian/uhistorian.crt on the clients.
# Run setup_pi.sh, "web.sh setup" and services.sh first.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../../.." && pwd)"
DB="${UHIST_DB_NAME:-uhist_proto}"
LIB=/usr/local/lib/uhistorian
SITE=uhistorian-pi
CERT=/etc/ssl/uhistorian/uhistorian.crt
CERT_DAYS=820                      # iOS refuses more than 825 days
DROPIN=/etc/systemd/system/apache2.service.d/uhistorian.conf
REST_PATHS=(login tagvalue tagname tagvalue2 tagseries tagseries2 tagdetail taggroup taggrouptag notifstatus)
die() { echo "Error: $*" >&2; exit 1; }

[[ $EUID -eq 0 ]] || die "run with sudo."
USER_NAME="${SUDO_USER:-}"
[[ "$USER_NAME" =~ ^[a-z_][a-z0-9_-]*$ && "$USER_NAME" != root ]] \
    || die "run with sudo from the account that runs the uHistorian services."
[[ "$ROOT" =~ ^/[A-Za-z0-9._/-]+$ ]] || die "unsupported characters in the path: $ROOT"
[[ "$DB" =~ ^[a-z][a-z0-9_]*$ ]] || die "invalid database name: $DB"

make_cert() {          # $1 = --force to replace the certificate
    local args=(--host "$(hostname -s)" --alt "$(hostname -s).local" --days "$CERT_DAYS") name
    for name in $(cat "$LIB/hosts"); do args+=(--alt "$name"); done
    bash "$ROOT/ETC/Install/uhist-web-deploy/generate_cert.sh" "${args[@]}" ${1:+"$1"}
}

write_files() {
    local group aliases="" p f
    group="$(id -gn "$USER_NAME")"
    for p in "${REST_PATHS[@]}"; do
        aliases+="    WSGIScriptAlias /$p $LIB/rest.wsgi/$p process-group=uhrest"$'\n'
    done
    for f in web.wsgi rest.wsgi "$SITE.conf"; do
        local text; text="$(cat "$HERE/apache/$f.in")"
        text="${text//@REST_ALIASES@/${aliases%$'\n'}}"
        text="${text//@ROOT@/$ROOT}"; text="${text//@LIB@/$LIB}"; text="${text//@DB@/$DB}"
        text="${text//@USER@/$USER_NAME}"; text="${text//@GROUP@/$group}"
        text="${text//@HOST@/$(hostname -s)}"
        if [[ "$f" == *.conf ]]; then printf '%s\n' "$text" > "/etc/apache2/sites-available/$f"
        else printf '%s\n' "$text" > "$LIB/$f"; fi
    done
    # passwords: root keeps the files of /etc/uhistorian, the site gets a copy in memory
    install -d -m 755 "${DROPIN%/*}"
    {
        echo "# written by apache.sh (uHistorian)"
        echo "[Unit]"
        echo "After=postgresql.service"
        echo "[Service]"
        echo "RuntimeDirectory=uhist-web"
        while read -r name file; do
            echo "ExecStartPre=/usr/bin/install -o $USER_NAME -g root -m 400 /etc/uhistorian/$file /run/uhist-web/$name"
        done <<LIST
db_service pgsql/uhdb_service
db_web pgsql/uhdb_web
db_rest pgsql/uhdb_rest
jwt_secret rest/jwt_secret
django_secret_key web/django_secret_key
LIST
    } > "$DROPIN"
    install -d -o "$USER_NAME" -g "$group" -m 755 /var/log/uhist-pg
    # images, scripts and styles, served by Apache itself (no password needed to collect them)
    install -d -m 755 /var/www/uhistorian
    install -d -o "$USER_NAME" -g "$group" -m 755 /var/www/uhistorian/assets
    chown -Rh "$USER_NAME:$group" /var/www/uhistorian/assets      # installed before by another account
    local none=unused
    runuser -u "$USER_NAME" -- env UHIST_DB_ENGINE=postgresql UHIST_UHDB_WEB="$none" \
        UHIST_DB_PASSWORD="$none" UHIST_DJANGO_SECRET_KEY="$none" PYTHONDONTWRITEBYTECODE=1 \
        UHIST_LIB_DIR="$ROOT/BIN/Lib" PYTHONPATH="$ROOT/BIN/Lib" \
        "$ROOT/WEB/venv/bin/python" "$ROOT/WEB/UHist/manage.py" collectstatic --noinput --clear -v 0
}

answers() {            # the site and the API answer over HTTPS, with this certificate
    local i code_web="" code_rest=""
    for i in $(seq 20); do
        code_web="$(curl -s -o /dev/null -w '%{http_code}' --cacert "$CERT" https://127.0.0.1/ || true)"
        # 401: the API is loaded and asks for a token
        code_rest="$(curl -s -o /dev/null -w '%{http_code}' --cacert "$CERT" https://127.0.0.1/taggroup/ || true)"
        [[ "$code_web" == 200 && "$code_rest" == 401 ]] && return 0
        sleep 2
    done
    echo "Web site: $code_web (200 expected), REST API: $code_rest (401 expected)." >&2
    return 1
}

start_apache() {
    apache2ctl configtest 2>&1 | grep -v 'Syntax OK' || true
    apache2ctl configtest >/dev/null 2>&1 || die "Apache configuration refused, see above."
    systemctl daemon-reload
    systemctl enable --quiet apache2
    systemctl restart apache2
}

case "${1:-}" in
install)
    shift
    install -d -m 755 "$LIB"; touch "$LIB/hosts"
    while (( $# )); do
        [[ "$1" == --alt && "${2:-}" =~ ^[A-Za-z0-9]([A-Za-z0-9.-]{0,251})$ ]] || die "unknown option: $1 ${2:-}"
        grep -qxF "$2" "$LIB/hosts" || { echo "$2" >> "$LIB/hosts"; NEW_NAME=1; }
        shift 2
    done
    for f in "$ROOT/BIN/venv/bin/python" "$ROOT/WEB/venv/bin/python" /etc/uhistorian/web/django_secret_key \
             /etc/uhistorian/pgsql/uhdb_service /etc/uhistorian/pgsql/uhdb_web \
             /etc/uhistorian/pgsql/uhdb_rest /etc/uhistorian/rest/jwt_secret; do
        [[ -e "$f" ]] || die "missing $f: run setup_pi.sh, then web.sh setup."
    done
    if ! dpkg -s apache2 libapache2-mod-wsgi-py3 curl >/dev/null 2>&1; then
        apt-get update -q
        DEBIAN_FRONTEND=noninteractive apt-get install -y -q --no-install-recommends \
            apache2 libapache2-mod-wsgi-py3 openssl curl
    fi
    FIRST=1; [[ -e "/etc/apache2/sites-enabled/$SITE.conf" ]] && FIRST=0
    make_cert ${NEW_NAME:+--force}
    write_files
    a2enmod -q ssl wsgi rewrite
    a2dissite -q 000-default default-ssl >/dev/null 2>&1 || true
    a2ensite -q "$SITE"
    start_apache
    if ! answers; then
        tail -n 15 /var/log/apache2/uhistorian_error.log >&2 || true
        (( FIRST )) || die "Apache does not answer, see above."
        a2dissite -q "$SITE"; systemctl reload apache2 || true
        die "Apache does not answer: site disabled, ports 8000 and 3333 still in service."
    fi
    systemctl disable --quiet --now uhpg-web uhpg-rest 2>/dev/null || true
    if [[ -f /etc/uhistorian/services/uhist-services.list ]]; then
        grep -vx uhpg-rest "$HERE/uhist-services.list" > /etc/uhistorian/services/uhist-services.list
    fi
    if command -v ufw >/dev/null && ufw status | grep -q '^Status: active'; then
        ufw allow 80,443/tcp >/dev/null; echo "Ports 80 and 443 opened in the firewall."
    fi
    echo "Web site and REST API: https://$(hostname -I | awk '{print $1}')/"
    echo "Certificate to install on the clients: $CERT"
    openssl x509 -in "$CERT" -noout -enddate -fingerprint -sha256
    ;;
cert)
    [[ -e "/etc/apache2/sites-enabled/$SITE.conf" ]] || die "run apache.sh install first."
    make_cert --force
    start_apache
    answers || die "Apache does not answer, see /var/log/apache2/uhistorian_error.log"
    echo "New certificate in service: install $CERT again on the clients."
    ;;
refresh)
    [[ -e "/etc/apache2/sites-enabled/$SITE.conf" ]] || die "run apache.sh install first."
    write_files
    start_apache
    answers || die "Apache does not answer, see /var/log/apache2/uhistorian_error.log"
    echo "Web site and REST API: https://$(hostname -I | awk '{print $1}')/"
    ;;
remove)
    a2dissite -q "$SITE" 2>/dev/null || true
    systemctl disable --quiet --now apache2 || true
    rm -f "$DROPIN"; systemctl daemon-reload
    bash "$HERE/services.sh" install
    ;;
*)
    echo "Usage: sudo bash apache.sh install [--alt NAME]... | cert | refresh | remove" >&2; exit 1
    ;;
esac
