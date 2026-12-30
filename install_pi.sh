#!/usr/bin/env bash
#################################################################################
#
#   uHistorian (c) 2020-2026 - PolyForm Shield License 1.0.0, see LICENSE
#
#   Title:      install_pi.sh
#   By:         M.Daigle
#   Date:       27DEC2026
#
#   Complete installation on a Raspberry Pi 4 or 5 with Ubuntu Server 24.04 (64-bit):
#       tar xzf uhist-pi.tar.gz
#       bash uhist-pi/install_pi.sh
#   All the questions come first. It can be run again if a step fails: what is
#   already there is kept. Also replaces a Pi: plug in the USB key of the backups.
#   One line per stage on the screen, details in ~/uhist-install.log, as install.sh
#   (SQL Server). Option --verbose: show every message.
#
#   29DEC2026: installs uh-update; a new database has no pending database update.
#
#################################################################################
set -Eeuo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
PG="$ROOT/ETC/Install/uhist-db-deploy-pg"
DB=uhist_proto
LOG="$HOME/uhist-install.log"
VERBOSE=0
case "${1:-}" in "") ;; --verbose) VERBOSE=1 ;; *) echo "Usage: bash install_pi.sh [--verbose]" >&2; exit 2 ;; esac
if [[ -t 1 ]]; then C_RED=$'\033[1;31m'; C_GRN=$'\033[1;32m'; C_OFF=$'\033[0m'; else C_RED=""; C_GRN=""; C_OFF=""; fi
BROKER_SECRET=/etc/uhistorian/mqtt/uh_mosquito
PASSPHRASE=/etc/uhistorian/backup/passphrase
APT_WAIT=/etc/apt/apt.conf.d/99uhist-wait

die() { echo "Error: $*" >&2; exit 1; }
sql() { (cd /tmp && sudo -u postgres psql -X -q -tA -v ON_ERROR_STOP=1 "$@"); }
has_db() { command -v psql >/dev/null && [[ "$(sql -d postgres -c "SELECT 1 FROM pg_database WHERE datname='$DB'" 2>/dev/null)" == 1 ]]; }
yes_no() {             # $1 = question, $2 = default (y or n)
    local a hint="y/N"; [[ "$2" == y ]] && hint="Y/n"
    read -rp "$1 [$hint] " a || die "input aborted"
    [[ "${a:-$2}" =~ ^[yYoO] ]]
}
ask_secret() {         # $1 = variable, $2 = label, $3 = minimum length
    local a b
    while :; do
        IFS= read -rsp "$2 ($3 characters or more): " a || die "input aborted"; echo
        IFS= read -rsp "Again: " b || die "input aborted"; echo
        if [[ "$a" != "$b" ]]; then echo "  Not identical."
        elif (( ${#a} < $3 )); then echo "  Too short."
        elif [[ "$a" == *:* || "$a" == ' '* || "$a" == *' ' ]]; then echo "  No ':' and no space at the beginning or the end."
        else break; fi
    done
    printf -v "$1" '%s' "$a"
}
save_secret() {        # $1 = file, $2 = mode of its directory; the value comes on standard input
    sudo install -d -m 755 /etc/uhistorian
    sudo install -d -m "$2" -o root -g root "${1%/*}"
    sudo bash -c 'umask 077; cat > "$1"' _ "$1"
}

# ---------------------------------------------------------------- checks
[[ $EUID -ne 0 ]] || die "run without sudo, from your own account: the script calls sudo when needed."
[[ "$ROOT" =~ ^/[A-Za-z0-9._/-]+$ ]] || die "unsupported characters in the path: $ROOT"
[[ -f "$PG/setup_pi.sh" ]] || die "incomplete archive: $PG not found."
. /etc/os-release
[[ "${ID:-}" == ubuntu && "${VERSION_ID:-}" == 24.04 ]] || die "Ubuntu Server 24.04 is required (this is ${PRETTY_NAME:-unknown})."
[[ "$(getconf LONG_BIT)" == 64 ]] || die "the 64-bit version of Ubuntu is required."
(( $(df --output=avail -BM "$ROOT" | tail -1 | tr -dc 0-9) > 4000 )) || die "4 GB of free space are required."
echo "uHistorian: installation on this Raspberry Pi"
echo "The password asked now by sudo is the one of your Ubuntu account."
sudo -v || die "sudo is required."

# ---------------------------------------------------------------- questions
echo
ZONE="$(timedatectl show -p Timezone --value 2>/dev/null || cat /etc/timezone)"
[[ "$ZONE" == *UTC* || -z "$ZONE" ]] && ZONE=America/Toronto
while :; do
    read -rp "1. Time zone [$ZONE]: " answer || die "input aborted"
    answer="${answer:-$ZONE}"
    [[ "$answer" =~ ^[A-Za-z0-9_+/-]+$ && -f "/usr/share/zoneinfo/$answer" ]] && { ZONE="$answer"; break; }
    echo "  Unknown time zone. Examples: America/Toronto, Europe/Paris"
done

echo; echo "2. Backups on a USB key (every night, encrypted)"
RESTORE=0; NEW_PASS=""
KEY="$(sudo blkid -c /dev/null -L UHIST-BACKUP 2>/dev/null || true)"
if [[ -n "$KEY" ]]; then
    sudo install -d -m 700 /run/uhist-install
    copies=""
    if sudo mount -t ext4 -o ro "$KEY" /run/uhist-install; then
        copies="$(sudo ls -1 /run/uhist-install | grep -E "^$DB-.*\.dump\.gpg$" | sort || true)"
        sudo umount /run/uhist-install
    fi
    if [[ -n "$copies" ]] && ! has_db; then
        echo "   Backup key found. Newest copy: $(tail -1 <<<"$copies")"
        if yes_no "   Restore it on this Pi?" n; then RESTORE=1; fi
    else
        echo "   Backup key found."
    fi
elif lsblk -dnpo NAME,SIZE,MODEL,TRAN | awk '$NF == "usb"' | grep -q .; then
    lsblk -dnpo NAME,SIZE,MODEL,TRAN | awk '$NF == "usb" {print "   " $0}'
    read -rp "   Name of the key to prepare, it will be ERASED (Enter: later): " answer || die "input aborted"
    if [[ -n "$answer" ]]; then sudo bash "$PG/backup.sh" format "$answer"; KEY="$answer"; fi
else
    echo "   No USB key plugged in: it can be prepared later with backup.sh."
fi
if ! sudo test -s "$PASSPHRASE"; then
    if (( RESTORE )); then
        IFS= read -rsp "   Passphrase of the copies: " NEW_PASS; echo
        [[ -n "$NEW_PASS" ]] || die "the passphrase is required to restore."
    elif [[ -n "$KEY" ]] || yes_no "   Set up the nightly backup now (2 copies on the Pi until a key is there)?" y; then
        echo "   Keep the passphrase elsewhere (password manager): without it the copies of the key are lost."
        ask_secret NEW_PASS "   Passphrase" 12
    fi
fi

ADMIN=""; ADMIN_PASS=""
if (( RESTORE )); then
    echo; echo "3. Web site: the accounts of the copy are restored."
elif has_db && [[ "$(sql -d "$DB" -c "SELECT count(*) > 0 FROM scadmin_scuser WHERE is_superuser = 1 AND is_active = 1" 2>/dev/null)" == t ]]; then
    echo; echo "3. Web site: there is already an administrator."
else
    echo; echo "3. Administrator of the web site"
    while :; do
        read -rp "   User name [admin]: " ADMIN || die "input aborted"
        ADMIN="${ADMIN:-admin}"
        [[ "$ADMIN" =~ ^[A-Za-z0-9_.@-]{1,50}$ ]] && break
        echo "  Letters, digits and . _ @ - only."
    done
    ask_secret ADMIN_PASS "   Password" 8
fi

echo; echo "4. MQTT"
MQTT=0; MQTT_PASS=""
if sudo test -s "$BROKER_SECRET"; then
    echo "   Broker already set up."; MQTT=1
elif yes_no "   Install the Mosquitto broker on this Pi?" y; then
    MQTT=1; echo "   Account of the devices: uh_mosquito"
    ask_secret MQTT_PASS "   Its password" 8
fi

echo; echo "5. HTTPS"
ALT=()
read -rp "   Other name of this Pi, for example for a VPN (Enter: none): " answer || die "input aborted"
if [[ -n "$answer" ]]; then
    [[ "$answer" =~ ^[A-Za-z0-9]([A-Za-z0-9.-]{0,251})$ ]] || die "invalid name: $answer"
    ALT=(--alt "$answer")
fi

echo; echo "No more questions. The installation takes 10 to 30 minutes. Log: $LOG"
yes_no "Start?" y || die "nothing installed."

# ---------------------------------------------------------------- display
fmt_time() { if (( $1 < 60 )); then printf '%d s' "$1"; else printf '%d min %02d s' $(( $1 / 60 )) $(( $1 % 60 )); fi; }
stage_log() { tail -n "+$(( $1 + 1 ))" "$LOG" | sed -E 's/\x1b\[[0-9;]*m//g'; }      # $1 = lines before the stage

show_progress() {      # in the background; the stage keeps the terminal, sudo needs it
    local label="$1" before="$2" start=$SECONDS cols step line
    while :; do
        cols="$(tput cols 2>/dev/null || echo 80)"
        step="$(stage_log "$before" | grep -E '^=== ' | tail -n 1 | sed 's/^=== //' || true)"
        line="  [ .. ] $label $(fmt_time $(( SECONDS - start )))${step:+  $step}"
        printf '\r\033[K%s' "${line:0:cols-1}"
        sleep 1
    done
}

run_stage() {          # $1 = title, $2 = function
    local label before start=$SECONDS rc
    N=$((N + 1)); label="$(printf '%d/%d  %-28s' "$N" "$TOTAL" "$1")"
    printf '\n######## %s  %s\n' "$(date +%T)" "$1" >> "$LOG"
    before="$(wc -l < "$LOG")"
    set +e
    if (( VERBOSE )); then
        printf '\n== %s ==\n' "$label"
        ( set -e; "$2" ) 2>&1 </dev/null | tee -a "$LOG"; rc=${PIPESTATUS[0]}
    else
        if [[ -t 1 ]]; then show_progress "$label" "$before" & PROGRESS=$!; fi
        ( set -e; "$2" ) >> "$LOG" 2>&1 </dev/null; rc=$?
        stop_progress
    fi
    set -e
    if (( rc == 0 )); then
        printf '  [%s OK %s] %s %s\n' "$C_GRN" "$C_OFF" "$label" "$(fmt_time $(( SECONDS - start )))"; return
    fi
    printf '  [%sFAIL%s] %s %s\n' "$C_RED" "$C_OFF" "$label" "$(fmt_time $(( SECONDS - start )))"
    if (( ! VERBOSE )); then
        printf '\n  Last lines of the log:\n'
        stage_log "$before" | grep -v '^[[:space:]]*$' | tail -n 15 | sed 's/^/    /' || true
    fi
    echo; echo "The installation stopped. Correct the problem, then run the same command again:"
    echo "  bash $ROOT/install_pi.sh"
    echo "Full log: $LOG"
    exit 1
}

# ---------------------------------------------------------------- stages
stage_system() {
    if [[ -n "$NEW_PASS" ]]; then printf %s "$NEW_PASS" | save_secret "$PASSPHRASE" 700; fi
    if [[ -n "$MQTT_PASS" ]]; then printf %s "$MQTT_PASS" | save_secret "$BROKER_SECRET" 750; fi
    echo "=== Time zone"
    sudo timedatectl set-timezone "$ZONE"          # before PostgreSQL, which keeps it
    date
    # a new Ubuntu updates itself in the background: wait for it instead of failing
    echo "=== Waiting for the updates of Ubuntu"
    echo 'DPkg::Lock::Timeout "900";' | sudo tee "$APT_WAIT" >/dev/null
    if command -v cloud-init >/dev/null; then sudo cloud-init status --wait >/dev/null 2>&1 || true; fi
    for _ in $(seq 90); do
        if sudo flock -n /var/lib/apt/lists/lock true 2>/dev/null; then break; fi
        sleep 10
    done
    if (( $(awk '/MemTotal/ {print $2}' /proc/meminfo) < 3500000 )) && [[ -z "$(swapon --noheadings --show 2>/dev/null)" && ! -e /swapfile ]]; then
        echo "=== Swap"
        sudo fallocate -l 2G /swapfile
        sudo chmod 600 /swapfile
        sudo mkswap /swapfile
        sudo swapon /swapfile
        echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab >/dev/null
        echo "2 GB of swap added."
    fi
}
stage_database() {
    bash "$PG/setup_pi.sh"
    sql -d postgres -c "ALTER DATABASE $DB SET timezone = '$ZONE'"
}
stage_web() {
    bash "$PG/web.sh" setup
    # a new database is already up to date: the database updates are not for it
    if (( NEW_DB && ! RESTORE )); then
        sudo env DB="$DB" bash -c 'set -e; . "$1/lib/dbupdate_pg.sh"; db_updates_table; db_updates_mark_all "$2"' \
            _ "$ROOT/ETC/Install" "$PG/updates"
    fi
    if [[ -n "$ADMIN" ]]; then
        echo "=== Administrator"
        DJANGO_SUPERUSER_PASSWORD="$ADMIN_PASS" bash "$PG/web.sh" admin "$ADMIN"
    fi
}
stage_restore() {
    local old
    echo REPLACE | sudo bash "$PG/backup.sh" replace
    if (( NEW_DB )); then      # the empty database created a few minutes ago
        for old in $(sql -d postgres -c "SELECT datname FROM pg_database WHERE datname ~ '^${DB}_old_[0-9]+_[0-9]+\$'"); do
            (cd /tmp && sudo -u postgres dropdb "$old")
        done
    fi
    bash "$PG/web.sh" setup    # objects added since the copy
}
stage_services() {
    local id
    echo "=== Services"
    sudo bash "$PG/services.sh" install
    sudo install -m 755 "$ROOT/ETC/Install/uh-update" /usr/local/sbin/uh-update
    if (( MQTT )); then echo "=== Mosquitto broker"; sudo bash "$PG/mosquitto.sh"; fi
    echo "=== Interfaces"
    sudo bash "$PG/interfaces.sh"
    if (( RESTORE && MQTT )); then
        for id in $(sql -d "$DB" -c "SELECT instanceid FROM datasourceinstance WHERE datasourceid = 5 AND active = 1"); do
            sudo /usr/local/sbin/uhist-iface-service start uhmqtt "$id"
            echo "MQTT interface $id started."
        done
    fi
}
stage_https() { sudo bash "$PG/apache.sh" install ${ALT[@]+"${ALT[@]}"}; }
stage_backup() { sudo bash "$PG/backup.sh" install; }

# ---------------------------------------------------------------- installation
KEEPALIVE=""; PROGRESS=""
stop_progress() {
    if [[ -n "$PROGRESS" ]]; then
        kill "$PROGRESS" 2>/dev/null || true; wait "$PROGRESS" 2>/dev/null || true
        PROGRESS=""; printf '\r\033[K'
    fi
}
cleanup() {
    stop_progress
    [[ -z "$KEEPALIVE" ]] || kill "$KEEPALIVE" 2>/dev/null || true
    sudo -n rm -f -- "${APT_WAIT:?}" 2>/dev/null || true
}
trap cleanup EXIT
trap 'stop_progress; echo; echo "Interrupted. To continue later:  bash $ROOT/install_pi.sh"; exit 130' INT TERM
( while sleep 50; do sudo -n true || exit; done ) >/dev/null 2>&1 & KEEPALIVE=$!       # sudo does not ask again
printf '\n===== uHistorian installer, %s =====\n' "$(date -Is)" >> "$LOG"
NEW_DB=1; if has_db; then NEW_DB=0; fi
BACKUP=0; if [[ -n "$NEW_PASS" ]] || sudo test -s "$PASSPHRASE"; then BACKUP=1; fi
N=0; TOTAL=$((5 + RESTORE + BACKUP))
echo
run_stage "System settings" stage_system
run_stage "Database and programs" stage_database
run_stage "Web site" stage_web
if (( RESTORE )); then run_stage "Restoration of the copy" stage_restore; fi
if (( MQTT )); then run_stage "Services and MQTT broker" stage_services; else run_stage "Services" stage_services; fi
run_stage "Apache and HTTPS" stage_https
if (( BACKUP )); then run_stage "Nightly backup" stage_backup; fi
unset NEW_PASS MQTT_PASS ADMIN_PASS

# ---------------------------------------------------------------- result
echo
status="$(bash "$PG/services.sh" status 2>/dev/null || true)"
down="$(grep -vE '^[^ ]+ +active,' <<<"$status" || true)"
if [[ -z "$down" ]]; then echo "${C_GRN}uHistorian is installed and running.${C_OFF}"
else echo "${C_RED}uHistorian is installed, but not everything is running:${C_OFF}"; sed 's/^/  /' <<<"$down"; fi
IP="$(hostname -I | awk '{print $1}')"
cat <<TXT

  Web site      : https://$IP/${ADMIN:+        (sign in as $ADMIN)}
  REST service  : https://$IP/
  Certificate   : /etc/ssl/uhistorian/uhistorian.crt   (to install on your devices)
  Log           : $LOG
  Guide         : $PG/README-web.md
TXT
if (( RESTORE )); then
    echo
    echo "Not in the copies: OpenWeather key (save it again on the Parameters page), Telegram and Pushover tokens."
    if (( ! MQTT )); then echo "MQTT: run mosquitto.sh, then save the instance again on the Parameters page."; fi
fi
