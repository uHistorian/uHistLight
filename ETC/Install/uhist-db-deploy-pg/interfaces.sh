#!/usr/bin/env bash
# uHistorian PostgreSQL prototype: interfaces and services of the Parameters page  (27DEC2026)
# Sections "Interface Open Weather", "Interface MQTT" and "Services uHistorian".
# Usage: sudo bash interfaces.sh [database]          (can be run again, e.g. after an update)
# Installs what lets the web site manage the services (root-owned helper, unit models,
# list of the services, sudo rule limited to that helper) and shows the sections.
# Run setup_pi.sh, "web.sh setup" and services.sh first; mosquitto.sh before for MQTT.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../../.." && pwd)"
DB="${1:-uhist_proto}"
HELPER=/usr/local/sbin/uhist-iface-service
MODELS=/etc/uhistorian/services
SUDOERS=/etc/sudoers.d/uhist-interfaces
UNIT_DIR="${UHIST_UNIT_DIR:-/etc/systemd/system}"
die() { echo "Error: $*" >&2; exit 1; }
pg() { (cd /tmp && sudo -u postgres psql -X -q -v ON_ERROR_STOP=1 -d "$DB" "$@"); }

[[ $EUID -eq 0 ]] || die "run with sudo."
USER_NAME="${SUDO_USER:-}"
[[ "$USER_NAME" =~ ^[a-z_][a-z0-9_-]*$ && "$USER_NAME" != root ]] \
    || die "run with sudo from the account that runs the uHistorian services."
[[ "$DB" =~ ^[a-z][a-z0-9_]*$ ]] || die "invalid database name: $DB"
[[ "$ROOT" =~ ^/[A-Za-z0-9._/-]+$ ]] || die "unsupported characters in the path: $ROOT"
[[ -s /etc/uhistorian/pgsql/uhdb_service ]] || die "run web.sh setup first."
"$ROOT/BIN/venv/bin/python" -c 'import paho.mqtt, requests, schedule' 2>/dev/null \
    || die "Python packages are missing: run setup_pi.sh again."

TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT

install -d -o root -g root -m 755 "$MODELS"
install -o root -g root -m 755 "$ROOT/ETC/Install/SystemFiles/uhist-iface-service" "$HELPER"
for model in uhmqtt uhopenweather; do
    sed -e "s|@ROOT@|$ROOT|g" -e "s|@USER@|$USER_NAME|g" "$HERE/$model.service.in" > "$TMP/model"
    install -o root -g root -m 644 "$TMP/model" "$MODELS/$model.service.in"
done
# services the web site may control, section "Services uHistorian"
install -o root -g root -m 644 "$HERE/uhist-services.list" "$MODELS/uhist-services.list"
if [[ -e /etc/apache2/sites-enabled/uhistorian-pi.conf ]]; then     # REST API served by Apache
    sed -i '/^uhpg-rest$/d' "$MODELS/uhist-services.list"
fi
# the API key is saved there by the Parameters page
[[ -d /etc/uhistorian/openweather ]] || install -d -o root -g root -m 750 /etc/uhistorian/openweather

printf '%s ALL=(root) NOPASSWD: %s\n' "$USER_NAME" "$HELPER" > "$TMP/sudoers"
visudo -cf "$TMP/sudoers" >/dev/null || die "invalid sudo rule."
install -o root -g root -m 440 "$TMP/sudoers" "$SUDOERS"

pg -c "UPDATE parametertype SET active = 1 WHERE parametertype IN (6, 8)"
if [[ -d /etc/uhistorian/mqtt ]]; then
    pg -c "UPDATE parametertype SET active = 1 WHERE parametertype = 7"
else
    echo "MQTT section left hidden: run mosquitto.sh, then this script again."
fi

# existing instances: apply the new model and program
for prefix in uhmqtt uhopenweather; do
    for unit in "$UNIT_DIR/$prefix"[0-9]*.service; do
        [[ -e "$unit" ]] || continue
        id="${unit##*/"$prefix"}"; id="${id%.service}"
        if systemctl is-enabled -q "$prefix$id"; then
            "$HELPER" restart "$prefix" "$id"
            echo "$prefix$id restarted."
        fi
    done
done

echo "Ready: Parameters page of the web site, sections of the interfaces and services."
