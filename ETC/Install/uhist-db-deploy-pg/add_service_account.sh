#!/usr/bin/env bash
# uHistorian PostgreSQL prototype: account of the services  (26DEC2026)
# Usage: sudo ./add_service_account.sh [database]
# The password is generated once, kept in /etc/uhistorian/pgsql/uhdb_service, never displayed.
set -euo pipefail
DB="${1:-uhist_proto}"
ACCOUNT=uhdb_service
DIR=/etc/uhistorian/pgsql
SECRET="$DIR/$ACCOUNT"
[[ $EUID -eq 0 ]] || { echo "Run with sudo." >&2; exit 1; }
[[ "$DB" =~ ^[a-z][a-z0-9_]*$ ]] || { echo "Invalid database name: $DB" >&2; exit 1; }
pg() { (cd /tmp && sudo -u postgres psql -X -q -v ON_ERROR_STOP=1 "$@"); }
[[ "$(pg -tAc "SELECT 1 FROM pg_database WHERE datname='$DB'")" == 1 ]] \
    || { echo "Database $DB not found: run deploy.sh first." >&2; exit 1; }

GROUP=root; getent group uhsecrets >/dev/null && GROUP=uhsecrets
install -d -m 755 /etc/uhistorian
install -d -m 750 -o root -g "$GROUP" "$DIR"
[[ -s "$SECRET" ]] || (umask 077; openssl rand -hex 24 > "$SECRET")
chown root:"$GROUP" "$SECRET"; chmod 640 "$SECRET"

[[ "$(pg -tAc "SELECT 1 FROM pg_roles WHERE rolname='$ACCOUNT'")" == 1 ]] \
    || pg -c "CREATE ROLE $ACCOUNT LOGIN"
# sent on standard input: the password never appears in the process list
printf "ALTER ROLE %s PASSWORD '%s';\n" "$ACCOUNT" "$(cat "$SECRET")" | pg
pg -d "$DB" -c "GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO $ACCOUNT"
# not for the services: accounts and sessions of the web site
pg -d "$DB" -tAc "SELECT format('REVOKE ALL ON %I FROM %I;', tablename, '$ACCOUNT') FROM pg_tables
    WHERE schemaname = 'public' AND (tablename LIKE 'scadmin%' OR tablename = 'django_session')" | pg -d "$DB"
echo "Account $ACCOUNT ready on database $DB."
