#!/usr/bin/env bash
# uHistorian PostgreSQL prototype: nightly backup and maintenance  (27DEC2026)
# Same role as the SQL Server Agent job SC_Database_Maintenance.
#   sudo bash backup.sh format /dev/sdX   prepare a USB key: ERASES it (asks first)
#   sudo bash backup.sh install           passphrase, daily task at 00:30
#   sudo bash backup.sh now               run the task at once
#   sudo bash backup.sh status            next run, last results, copies
#   sudo bash backup.sh restore [FILE]    restore into a separate database, uhist_restore
#   sudo bash backup.sh replace [FILE]    restore, then put it in service (asks first; the
#                                         database in service is kept under another name)
#   sudo bash backup.sh remove            remove the task (the copies are kept)
# Copies: /var/backups/uhistorian (last 2) and the USB key (7 daily, 4 weekly, encrypted).
# The key is mounted during the task only: it can be unplugged at any other time.
# No uHistorian data is ever deleted.
set -euo pipefail
DB="${UHIST_DB_NAME:-uhist_proto}"
LABEL=UHIST-BACKUP                  # several keys can be prepared and alternated
LOCAL=/var/backups/uhistorian
MNT=/run/uhist-backup-usb
PASS=/etc/uhistorian/backup/passphrase
SELF=/usr/local/sbin/uhist-backup   # root-owned copy: the task runs as root
UNIT_DIR="${UHIST_UNIT_DIR:-/etc/systemd/system}"
KEEP_LOCAL=2; KEEP_DAILY=7; KEEP_WEEKLY=4
export LC_ALL=C.UTF-8

die() { echo "Error: $*" >&2; exit 1; }
[[ $EUID -eq 0 ]] || die "run with sudo."
[[ "$DB" =~ ^[a-z][a-z0-9_]*$ ]] || die "invalid database name: $DB"
as_pg() { (cd /tmp && exec runuser -u postgres -- "$@"); }
sql() { as_pg psql -X -q -tA -v ON_ERROR_STOP=1 "$@"; }

pg_bin() { echo "/usr/lib/postgresql/$(($(sql -d postgres -c 'SHOW server_version_num') / 10000))/bin"; }

# ---------------------------------------------------------------- USB key
usb_mount() { install -d -m 700 "$MNT"; mount -t ext4 -o nosuid,nodev,noexec,noatime "$1" "$MNT"; }
usb_umount() { if mountpoint -q "$MNT"; then sync; umount "$MNT"; fi; }
usb_device() { blkid -c /dev/null -L "$LABEL" 2>/dev/null || true; }
trap usb_umount EXIT

gpg_run() {            # own directory: nothing is written in the home of root
    local home rc=0; home="$(mktemp -d)"
    GNUPGHOME="$home" gpg --batch --yes --quiet --no-tty --pinentry-mode loopback "$@" || rc=$?
    GNUPGHOME="$home" gpgconf --kill gpg-agent 2>/dev/null || true
    rm -rf -- "${home:?}"
    return $rc
}

# ---------------------------------------------------------------- nightly task
ERRORS=0
log() {                # $1 = 1 information, 3 error: journal and Messages page
    echo "$2"
    if [[ "$1" == 3 ]]; then ERRORS=1; fi
    sql -d "$DB" -v code="$1" -v msg="${2:0:900}" >/dev/null 2>&1 <<'SQL' || true
INSERT INTO messagelog (appname, timestamp, messagelog, messagecode) VALUES ('Backup', getdate(), :'msg', :code);
SQL
}

rotate_usb() {         # the newest 7, then the newest of each of the 4 weeks before
    local f n=0 week last="" weeks=0
    while read -r f; do
        n=$((n + 1))
        week="$(date -d "$(sed -E 's/.*-([0-9]{4}-[0-9]{2}-[0-9]{2})_.*/\1/' <<<"$f")" +%G-%V)"
        if (( n <= KEEP_DAILY )); then last="$week"; continue; fi
        if [[ "$week" != "$last" ]] && (( weeks < KEEP_WEEKLY )); then
            last="$week"; weeks=$((weeks + 1)); continue
        fi
        rm -f -- "${MNT:?}/${f:?}"
    done < <(cd "$MNT" && ls -1 | grep -E "^$DB-[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{6}\.dump\.gpg$" | sort -r)
}

copy_to_usb() {        # $1 = dump file
    local dev file size free sum_local sum_usb
    dev="$(usb_device)"
    [[ -n "$dev" ]] || { log 3 "Backup: USB key $LABEL not found, copy kept on the Pi only"; return; }
    [[ -s "$PASS" ]] || { log 3 "Backup: passphrase missing, nothing copied to the USB key"; return; }
    usb_mount "$dev" || { log 3 "Backup: USB key cannot be mounted"; return; }
    rm -f -- "${MNT:?}"/uhist*.part
    size="$(stat -c %s "$1")"; free="$(df --output=avail -B1 "$MNT" | tail -1)"
    if (( free < size + size / 10 + 10485760 )); then
        log 3 "Backup: USB key full, nothing copied ($((free / 1048576)) MB free, $((size / 1048576)) MB needed)"; return
    fi
    file="$(basename "$1").gpg"
    if ! gpg_run --symmetric --cipher-algo AES256 -z 0 --passphrase-file "$PASS" -o "$MNT/$file.part" "$1"; then
        rm -f -- "${MNT:?}/${file:?}.part"; log 3 "Backup: writing to the USB key failed"; return
    fi
    # read again from the key itself, not from the memory of the Pi
    usb_umount; usb_mount "$dev" || { log 3 "Backup: USB key lost during the copy"; return; }
    sum_local="$(sha256sum < "$1")"
    sum_usb="$(gpg_run --decrypt --passphrase-file "$PASS" "$MNT/$file.part" 2>/dev/null | sha256sum || true)"
    if [[ "$sum_local" != "$sum_usb" ]]; then
        rm -f -- "${MNT:?}/${file:?}.part"; log 3 "Backup: the copy on the USB key is not identical, key to replace?"; return
    fi
    mv -- "$MNT/$file.part" "$MNT/$file"
    rotate_usb
    free="$(df --output=avail -B1 "$MNT" | tail -1)"
    (( free > size * 3 )) || log 3 "Backup: USB key almost full ($((free / 1048576)) MB free)"
    log 1 "Backup copied to the USB key and verified: $file"
    usb_umount
}

run_task() {
    local dump tmp f
    exec 9>/run/uhist-backup.lock; flock -n 9 || die "a backup is already running."
    install -d -o root -g root -m 700 "$LOCAL"
    dump="$LOCAL/$DB-$(date +%F_%H%M%S).dump"; tmp="$dump.part"
    rm -f -- "${LOCAL:?}"/uhist*.part
    # custom format: compressed, one table can be restored alone
    if as_pg pg_dump -Fc -d "$DB" > "$tmp" && as_pg pg_restore -f /dev/null < "$tmp"; then
        mv -- "$tmp" "$dump"
        log 1 "Backup done: $(basename "$dump"), $(du -h "$dump" | cut -f1)"
        while read -r f; do rm -f -- "${LOCAL:?}/${f:?}"; done \
            < <(cd "$LOCAL" && ls -1 | grep -E "^$DB-.*\.dump$" | sort -r | tail -n +$((KEEP_LOCAL + 1)))
        copy_to_usb "$dump"
    else
        rm -f -- "${tmp:?}"; log 3 "Backup failed: no copy made (journalctl -u uhist-backup)"
    fi
    usb_umount
    # DBCC CHECKDB
    # (Ubuntu does not put pg_amcheck in /usr/bin)
    if as_pg "$(pg_bin)/pg_amcheck" --install-missing -d "$DB"; then echo "Integrity: OK"
    else log 3 "Database integrity check failed (journalctl -u uhist-backup)"; fi
    # statistics and free space (autovacuum already does most of it)
    as_pg vacuumdb -q --analyze -d "$DB" || log 3 "Database maintenance failed (vacuumdb)"
    # indexes once a month, without blocking the services
    if [[ "$(date +%d)" == 01 ]]; then
        as_pg reindexdb -q --concurrently -d "$DB" || log 3 "Database maintenance failed (reindexdb)"
    fi
    (( ERRORS == 0 )) || exit 1        # OnFailure: message to the contacts of WatchDog
}

# ---------------------------------------------------------------- restoration
newest_file() {
    local dev f
    dev="$(usb_device)"
    if [[ -n "$dev" ]]; then
        usb_mount "$dev"
        f="$(ls -1 "$MNT" | grep -E "^$DB-.*\.dump\.gpg$" | sort | tail -1 || true)"
        if [[ -n "$f" ]]; then SOURCE="$MNT/$f"; return; fi
    fi
    f="$(ls -1 "$LOCAL" 2>/dev/null | grep -E "^$DB-.*\.dump$" | sort | tail -1 || true)"
    [[ -n "$f" ]] || die "no copy found on the USB key or in $LOCAL."
    SOURCE="$LOCAL/$f"
}

restore_copy() {       # $1 = file or nothing; result in the database uhist_restore
    local work pass dev d p
    SOURCE="${1:-}"
    if [[ -z "$SOURCE" ]]; then newest_file
    elif [[ "$SOURCE" != */* ]]; then       # a name shown by "status"
        dev="$(usb_device)"; [[ -z "$dev" ]] || usb_mount "$dev"
        if [[ -f "$MNT/$SOURCE" ]]; then SOURCE="$MNT/$SOURCE"; else SOURCE="$LOCAL/$SOURCE"; fi
    fi
    [[ -f "$SOURCE" ]] || die "file not found: $SOURCE"
    echo "Restoring $(basename "$SOURCE") into uhist_restore..."
    install -d -o root -g root -m 700 "$LOCAL"
    work="$LOCAL/uhist_restore.part"
    if [[ "$SOURCE" == *.gpg ]]; then
        pass="$PASS"
        if [[ ! -s "$PASS" ]]; then        # new Pi
            read -rsp "Passphrase of the copies: " p; echo
            pass="$(mktemp)"; printf %s "$p" > "$pass"; unset p
        fi
        if ! gpg_run --decrypt --passphrase-file "$pass" -o "$work" "$SOURCE"; then
            [[ "$pass" == "$PASS" ]] || rm -f -- "${pass:?}"
            rm -f -- "${work:?}"
            die "cannot decrypt: wrong passphrase or damaged file."
        fi
        [[ "$pass" == "$PASS" ]] || rm -f -- "${pass:?}"
    else
        cp -- "$SOURCE" "$work"
    fi
    usb_umount
    as_pg dropdb --if-exists uhist_restore
    as_pg createdb uhist_restore
    if ! as_pg pg_restore --exit-on-error --no-privileges -d uhist_restore < "$work"; then
        rm -f -- "${work:?}"; as_pg dropdb --if-exists uhist_restore
        die "restoration failed, nothing changed."
    fi
    rm -f -- "${work:?}"
    for d in "$DB" uhist_restore; do
        [[ "$(sql -d postgres -c "SELECT 1 FROM pg_database WHERE datname='$d'")" == 1 ]] || continue
        printf '%-14s %s\n' "$d" "$(sql -d "$d" -c "SELECT (SELECT count(*) FROM tags) || ' tags, ' ||
            (SELECT count(*) FROM tagdata) || ' values, last one ' || coalesce((SELECT max(timestamp)::timestamp(0)::text FROM tagdata), '-')")"
    done
}

case "${1:-}" in
format)
    dev="${2:-}"
    echo "USB disks of this Pi:"; lsblk -dpno NAME,SIZE,MODEL,TRAN | awk '$NF == "usb"' | grep . || echo "  none"
    [[ -n "$dev" ]] || die "give the name of the key, for example: backup.sh format /dev/sda"
    [[ -b "$dev" && "$(lsblk -dno TYPE "$dev")" == disk ]] || die "$dev is not a disk (give /dev/sda, not /dev/sda1)."
    [[ "$(lsblk -dno TRAN "$dev")" == usb ]] || die "$dev is not a USB disk."
    # never a disk used by the system, even on USB
    used="$(lsblk -nrpo NAME "$dev" | while read -r p; do findmnt -rno TARGET -S "$p" || true; done | grep -vE '^/(media|mnt)/' || true)"
    [[ -z "$used" ]] || die "$dev is used by the system ($used)."
    echo; lsblk -po NAME,SIZE,FSTYPE,LABEL,MODEL "$dev"; echo
    read -rp "Everything on $dev will be ERASED. Type ERASE to continue: " answer
    [[ "$answer" == ERASE ]] || die "nothing changed."
    for part in $(lsblk -nrpo NAME "$dev"); do
        while findmnt -rn -S "$part" >/dev/null; do umount "$part"; done
    done
    wipefs -qa "$dev"
    mkfs.ext4 -q -F -L "$LABEL" -m 0 "$dev"
    echo "Key ready: $dev, label $LABEL."
    ;;
install)
    HERE="$(cd "$(dirname "$0")" && pwd)"; ROOT="$(cd "$HERE/../../.." && pwd)"
    USER_NAME="${SUDO_USER:-}"
    [[ "$USER_NAME" =~ ^[a-z_][a-z0-9_-]*$ && "$USER_NAME" != root ]] \
        || die "run with sudo from the account that runs the uHistorian services."
    [[ "$ROOT" =~ ^/[A-Za-z0-9._/-]+$ ]] || die "unsupported characters in the path: $ROOT"
    command -v gpg >/dev/null || apt-get install -y -q gnupg
    install -d -m 755 /etc/uhistorian; install -d -o root -g root -m 700 "${PASS%/*}"
    if [[ ! -s "$PASS" ]]; then
        echo "Choose the passphrase of the copies (12 characters or more). Keep it elsewhere, for"
        echo "example in a password manager: without it, the copies of the USB key are lost."
        while :; do
            read -rsp "Passphrase: " p1; echo; read -rsp "Again: " p2; echo
            if [[ "$p1" != "$p2" ]]; then echo "Not identical."; continue; fi
            if (( ${#p1} < 12 )); then echo "Too short."; continue; fi
            break
        done
        (umask 077; printf %s "$p1" > "$PASS"); unset p1 p2
    fi
    install -o root -g root -m 755 "$HERE/backup.sh" "$SELF"
    sql -d "$DB" >/dev/null <<'SQL'
INSERT INTO messageprogram (programmid, programname)
SELECT max(programmid) + 1, 'Backup' FROM messageprogram
HAVING NOT EXISTS (SELECT 1 FROM messageprogram WHERE programname = 'Backup');
SQL
    cat > "$UNIT_DIR/uhist-backup.service" <<UNIT
[Unit]
Description=uHistorian: backup and maintenance of the database
After=postgresql.service
Requires=postgresql.service
OnFailure=uhist-backup-alert.service

[Service]
Type=oneshot
Environment=UHIST_DB_NAME=$DB
ExecStart=$SELF run
Nice=10
IOSchedulingClass=idle
UNIT
    cat > "$UNIT_DIR/uhist-backup.timer" <<'UNIT'
[Unit]
Description=uHistorian: backup every night

[Timer]
OnCalendar=*-*-* 00:30:00
# Pi switched off at 00:30: done after the next start
Persistent=true

[Install]
WantedBy=timers.target
UNIT
    creds=""
    for c in pushover telegram; do
        if [[ -d /etc/uhistorian/$c ]]; then creds+="LoadCredential=$c:/etc/uhistorian/$c"$'\n'; fi
    done
    cat > "$UNIT_DIR/uhist-backup-alert.service" <<UNIT
[Unit]
Description=uHistorian: message to the contacts of WatchDog, the backup failed
After=postgresql.service network-online.target

[Service]
Type=oneshot
User=$USER_NAME
LogsDirectory=uhist-pg
LoadCredential=db_service:/etc/uhistorian/pgsql/uhdb_service
${creds}RuntimeDirectory=uhist-backup-alert
NoNewPrivileges=true
Environment=UHIST_DB_NAME=$DB
ExecStart=/usr/bin/bash $HERE/service_run.sh backupalert
UNIT
    chmod 644 "$UNIT_DIR"/uhist-backup.service "$UNIT_DIR"/uhist-backup.timer "$UNIT_DIR"/uhist-backup-alert.service
    systemctl daemon-reload
    systemctl enable --quiet --now uhist-backup.timer
    if [[ -n "$(usb_device)" ]]; then echo "USB key found."
    else echo "No prepared USB key yet: sudo bash backup.sh format /dev/sdX"; fi
    echo "Backup every night at 00:30. Try it now: sudo bash backup.sh now"
    ;;
run) run_task ;;
now)
    [[ -x "$SELF" ]] || die "run backup.sh install first."
    if systemctl start uhist-backup.service; then echo "Backup done:"; else echo "Backup with errors:"; fi
    journalctl -u uhist-backup -n 12 --no-pager -o cat
    ;;
status)
    systemctl list-timers uhist-backup.timer --no-pager | sed -n 1,2p
    echo; echo "Last results:"
    sql -d "$DB" -c "SELECT timestamp::timestamp(0) || '  ' || messagelog FROM messagelog WHERE appname='Backup' ORDER BY timestamp DESC LIMIT 6"
    echo; echo "On the Pi ($LOCAL):"; ls -lh "$LOCAL" 2>/dev/null | awk '/dump$/ {print "  " $5 "  " $9}'
    dev="$(usb_device)"
    if [[ -z "$dev" ]]; then echo "USB key: not found"; exit 0; fi
    usb_mount "$dev"
    echo "On the USB key ($(df -h --output=avail "$MNT" | tail -1 | tr -d ' ') free):"
    ls -lh "$MNT" | awk '/gpg$/ {print "  " $5 "  " $9}'
    ;;
restore)
    restore_copy "${2:-}"
    echo "Restored next to the database in service, which is unchanged. When you have checked it:"
    echo "  sudo -u postgres dropdb uhist_restore"
    ;;
replace)
    HERE="$(cd "$(dirname "$0")" && pwd)"
    [[ -f "$HERE/add_service_account.sh" ]] || die "run it from the uHistorian folder: sudo bash backup.sh replace"
    restore_copy "${2:-}"
    echo
    read -rp "Put uhist_restore in service instead of $DB? Type REPLACE to continue: " answer
    [[ "$answer" == REPLACE ]] || die "nothing changed; the restored copy stays in uhist_restore."
    mapfile -t units < <(systemctl list-units --plain --no-legend --state=active 'uhpg-*.service' 'uhmqtt*.service' 'uhopenweather*.service' 'apache2.service' | awk '{print $1}')
    if (( ${#units[@]} )); then systemctl stop "${units[@]}"; fi
    old="${DB}_old_$(date +%Y%m%d_%H%M%S)"
    sql -d postgres -c "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname IN ('$DB','uhist_restore')" >/dev/null
    if [[ "$(sql -d postgres -c "SELECT 1 FROM pg_database WHERE datname='$DB'")" == 1 ]]; then
        sql -d postgres -c "ALTER DATABASE $DB RENAME TO $old"
    else old=""; fi
    sql -d postgres -c "ALTER DATABASE uhist_restore RENAME TO $DB"
    # a setting of the database itself is not in the copies: WatchDog needs local time
    tz="$(readlink -f /etc/localtime)"; tz="${tz#/usr/share/zoneinfo/}"
    if [[ "$tz" =~ ^[A-Za-z0-9_+/-]+$ && "$tz" != /* ]]; then
        sql -d postgres -c "ALTER DATABASE $DB SET timezone = '$tz'"
    fi
    for a in service web rest; do bash "$HERE/add_${a}_account.sh" "$DB"; done
    if (( ${#units[@]} )); then systemctl start "${units[@]}"; fi
    echo "Restored copy in service."
    [[ -z "$old" ]] || echo "Previous database kept as $old. To delete it later: sudo -u postgres dropdb $old"
    ;;
remove)
    systemctl disable --quiet --now uhist-backup.timer || true
    for f in "$UNIT_DIR/uhist-backup.service" "$UNIT_DIR/uhist-backup.timer" "$UNIT_DIR/uhist-backup-alert.service" "$SELF"; do
        rm -f -- "${f:?}"
    done
    systemctl daemon-reload
    echo "Task removed. The copies and the passphrase are kept."
    ;;
*)
    echo "Usage: sudo bash backup.sh format /dev/sdX | install | now | status | restore [FILE] | replace [FILE] | remove" >&2; exit 1
    ;;
esac
