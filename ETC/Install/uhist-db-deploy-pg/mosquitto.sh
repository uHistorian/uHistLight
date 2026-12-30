#!/usr/bin/env bash
# uHistorian PostgreSQL prototype: Mosquitto MQTT broker on the Pi  (27DEC2026)
# Usage: sudo bash mosquitto.sh [account]          (default account: uh_mosquito)
# Listens on port 1883 for the local network, password required, no TLS.
# The password is asked once and kept in /etc/uhistorian/mqtt/<account>, where the
# MQTT interface reads it. It is never written on a command line. Can be run again.
set -euo pipefail
ACCOUNT="${1:-uh_mosquito}"
DIR=/etc/uhistorian/mqtt
SECRET="$DIR/$ACCOUNT"
PASSWD=/etc/mosquitto/passwd_uhistorian
CONF=/etc/mosquitto/conf.d/uhistorian.conf
die() { echo "Error: $*" >&2; exit 1; }
[[ $EUID -eq 0 ]] || die "run with sudo."
[[ "$ACCOUNT" =~ ^[A-Za-z0-9_][A-Za-z0-9_.@-]*$ ]] || die "invalid account name: $ACCOUNT"

if ! command -v mosquitto_passwd >/dev/null || ! command -v mosquitto_pub >/dev/null \
   || [[ ! -x /usr/sbin/mosquitto ]]; then
    apt-get update -q
    apt-get install -y -q mosquitto mosquitto-clients
fi

GROUP=root; getent group uhsecrets >/dev/null && GROUP=uhsecrets
install -d -m 755 /etc/uhistorian
install -d -m 750 -o root -g "$GROUP" "$DIR"

TMP="$(mktemp -d)"; chmod 700 "$TMP"
trap 'rm -rf -- "$TMP"' EXIT

if [[ ! -s "$SECRET" ]]; then
    echo "Choose the password of the MQTT account '$ACCOUNT' (8 characters or more)."
    echo "You will also enter it in the devices that publish to this broker."
    while true; do
        IFS= read -rsp "Password: " first || die "input aborted"; echo
        IFS= read -rsp "Confirm : " second || die "input aborted"; echo
        if [[ "$first" != "$second" ]]; then echo "Passwords do not match."
        elif (( ${#first} < 8 )); then echo "Too short."
        elif [[ "$first" == *:* || "$first" == ' '* || "$first" == *' ' ]]; then
            echo "No ':' and no space at the beginning or the end."
        else break
        fi
    done
    (umask 077; printf '%s' "$first" > "$SECRET")
    unset first second
fi
chown root:"$GROUP" "$SECRET"; chmod 640 "$SECRET"

# broker password file: hashed in place, other accounts are kept
(umask 077; printf '%s:%s\n' "$ACCOUNT" "$(cat "$SECRET")" > "$TMP/new")
mosquitto_passwd -U "$TMP/new"
: > "$TMP/all"
if [[ -f "$PASSWD" ]]; then
    awk -F: -v a="$ACCOUNT" '$1 != a' "$PASSWD" > "$TMP/all"
fi
cat "$TMP/new" >> "$TMP/all"
install -o root -g mosquitto -m 640 "$TMP/all" "$PASSWD"

cat > "$CONF" <<CONFIG
# uHistorian: written by mosquitto.sh
listener 1883
allow_anonymous false
password_file $PASSWD
CONFIG
chmod 644 "$CONF"

systemctl enable -q mosquitto
systemctl restart mosquitto
sleep 2
systemctl is-active -q mosquitto || die "mosquitto did not start: journalctl -u mosquitto -n 30"

# test: refused without password, message received with it
mkdir "$TMP/anonymous" "$TMP/account"
if XDG_CONFIG_HOME="$TMP/anonymous" mosquitto_pub -t uhistorian/setup/test -m x 2>/dev/null; then
    die "the broker accepted a connection without password."
fi
for client in mosquitto_pub mosquitto_sub; do
    (umask 077; printf -- '-u %s\n-P %s\n' "$ACCOUNT" "$(cat "$SECRET")" > "$TMP/account/$client")
done
export XDG_CONFIG_HOME="$TMP/account"
mosquitto_pub -t uhistorian/setup/test -m ok -r
got="$(mosquitto_sub -t uhistorian/setup/test -C 1 -W 5)" || got=""
mosquitto_pub -t uhistorian/setup/test -n -r
[[ "$got" == ok ]] || die "the test message was not received."

echo "Mosquitto ready: $(hostname -I | awk '{print $1}'):1883, account $ACCOUNT (password required)."
