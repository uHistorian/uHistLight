#!/usr/bin/env bash
# uHistorian PostgreSQL prototype: account of the REST API  (27DEC2026)
# Usage: sudo ./add_rest_account.sh [database]
# The password and the key of the tokens are generated once, kept in /etc/uhistorian,
# never displayed.
set -euo pipefail
DB="${1:-uhist_proto}"
ACCOUNT=uhdb_rest
[[ $EUID -eq 0 ]] || { echo "Run with sudo." >&2; exit 1; }
[[ "$DB" =~ ^[a-z][a-z0-9_]*$ ]] || { echo "Invalid database name: $DB" >&2; exit 1; }
pg() { (cd /tmp && sudo -u postgres psql -X -q -v ON_ERROR_STOP=1 "$@"); }
[[ "$(pg -tAc "SELECT 1 FROM pg_database WHERE datname='$DB'")" == 1 ]] \
    || { echo "Database $DB not found: run deploy.sh first." >&2; exit 1; }

GROUP=root; getent group uhsecrets >/dev/null && GROUP=uhsecrets
install -d -m 755 /etc/uhistorian
for secret in "pgsql/$ACCOUNT" rest/jwt_secret; do
    install -d -m 750 -o root -g "$GROUP" "/etc/uhistorian/${secret%/*}"
    [[ -s "/etc/uhistorian/$secret" ]] || (umask 077; openssl rand -hex 32 > "/etc/uhistorian/$secret")
    chown root:"$GROUP" "/etc/uhistorian/$secret"; chmod 640 "/etc/uhistorian/$secret"
done

[[ "$(pg -tAc "SELECT 1 FROM pg_roles WHERE rolname='$ACCOUNT'")" == 1 ]] \
    || pg -c "CREATE ROLE $ACCOUNT LOGIN"
# sent on standard input: the password never appears in the process list
printf "ALTER ROLE %s PASSWORD '%s';\n" "$ACCOUNT" "$(cat "/etc/uhistorian/pgsql/$ACCOUNT")" | pg
# only what REST.py uses: read the tags, check a password, switch a notification on or off
pg -d "$DB" <<SQL
GRANT SELECT ON tags, tagsnapshot, tagdata, taggroup, taggrouptag, devicesensor,
                vwtagsnapshot_tags, vwtaggrouptag_rest TO $ACCOUNT;
GRANT SELECT (username, password, is_active) ON scadmin_scuser TO $ACCOUNT;
GRANT SELECT (notificationid), UPDATE (active) ON notification TO $ACCOUNT;
SQL
echo "Account $ACCOUNT ready on database $DB."
