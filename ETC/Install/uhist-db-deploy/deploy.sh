#!/usr/bin/env bash
# Deploy a new UHIST database and create the secret files (Ubuntu).
# Usage: sudo ./deploy.sh [-S server] [-U sysadmin_login] [-C]
#   -C  trust the server certificate (self-signed)
set -euo pipefail

SERVER="localhost"; ADMIN="sa"; TRUST=()
while getopts "S:U:C" opt; do
  case $opt in
    S) SERVER=$OPTARG ;;
    U) ADMIN=$OPTARG ;;
    C) TRUST=(-C) ;;
    *) echo "Usage: sudo $0 [-S server] [-U login] [-C]" >&2; exit 2 ;;
  esac
done

SECRETS=${UHIST_SECRETS_DIR:-/etc/uhistorian}
WEB_GROUP=${UHIST_WEB_GROUP:-www-data}
DIR=$(cd "$(dirname "$0")" && pwd)
SQLCMD=$(command -v sqlcmd || echo /opt/mssql-tools18/bin/sqlcmd)

die() { echo "ERROR: $*" >&2; exit 1; }

# ---- local checks, before anything is changed ----
[[ $EUID -eq 0 ]] || die "run with sudo (the secret files belong to root)"
[[ -x $SQLCMD ]] || die "sqlcmd not found (install mssql-tools18)"
getent group "$WEB_GROUP" >/dev/null || die "group $WEB_GROUP not found (install Apache first)"
for f in sql/uhdb_web web/django_secret_key sql/uhdb_admin sql/uhdb_rest sql/uhdb_service; do
  [[ ! -e $SECRETS/$f ]] || die "$SECRETS/$f already exists. This script only does new installations."
done

# ---- passwords: environment or prompt, never on the command line ----
ask() {  # ask VAR label
  if [[ -z ${!1+x} ]]; then read -rsp "$2: " "$1"; echo; fi
  [[ -n ${!1} ]] || die "$2 is required"
  if [[ ${!1} == *\'* || ${!1} == *'$('* ]]; then die "$2 cannot contain ' or \$("; fi
  export "$1"
}
ask SQLCMDPASSWORD   "Password of $ADMIN"
ask UHDB_ADMIN_PWD   "New password for uhdb_admin"
ask UHDB_WEB_PWD     "New password for uhdb_web"
ask UHDB_REST_PWD    "New password for uhdb_rest"
ask UHDB_SERVICE_PWD "New password for uhdb_service"

# ---- secret directories ----
install -d -m 755 -o root -g root "$SECRETS"
install -d -m 750 -o root -g "$WEB_GROUP" "$SECRETS/web"
install -d -m 700 -o root -g root "$SECRETS/sql" "$SECRETS/sys"

# ---- database ----
run() {  # run file [extra sqlcmd options]
  echo "== $1"
  "$SQLCMD" -S "$SERVER" -U "$ADMIN" "${TRUST[@]}" -b -I "${@:2}" -i "$DIR/sql/$1"
}

run 00_precheck.sql -x
run 01_database.sql -x
run 02_logins.sql
for f in 03_schema 04_procedures 05_triggers 06_permissions 07_base_data 08_verify; do
  run "$f.sql" -x
done

# ---- nightly maintenance and backup job (SQL Server Agent) ----
# YY_DB_BACKUP writes to this folder (path fixed in the procedure); mssql must be able to write there
BACKUP_DIR=/UHist/DATA/SQLBackup
case $SERVER in
  localhost*|127.0.0.1*|.|"(local)"*)
    if id mssql >/dev/null 2>&1; then install -d -m 750 -o mssql -g mssql "$BACKUP_DIR"
    else echo "NOTE: user mssql not found; create $BACKUP_DIR on the SQL Server host"; fi ;;
  *) echo "NOTE: create $BACKUP_DIR on the SQL Server host, owned by mssql" ;;
esac
JOB_OK=1
run 09_backup_job.sql -x || JOB_OK=0

# ---- secret files, written only after a successful deployment ----
write_secret() {  # write_secret file value group mode
  (umask 077; printf '%s' "$2" > "$SECRETS/$1")   # no trailing newline
  chown "root:$3" "$SECRETS/$1"
  chmod "$4" "$SECRETS/$1"
  echo "   $SECRETS/$1"
}
echo "== secret files"
write_secret sql/uhdb_web          "$UHDB_WEB_PWD" "$WEB_GROUP" 640
write_secret web/django_secret_key "$(head -c 48 /dev/urandom | base64 | tr -d '\n')" "$WEB_GROUP" 640
write_secret sql/uhdb_admin        "$UHDB_ADMIN_PWD" root 600
write_secret sql/uhdb_rest         "$UHDB_REST_PWD"  root 600
write_secret sql/uhdb_service      "$UHDB_SERVICE_PWD" root 600

if [[ $JOB_OK -eq 1 ]]; then
  echo "NOTE: the backup job needs SQL Server Agent: sudo /opt/mssql/bin/mssql-conf set sqlagent.enabled true && sudo systemctl restart mssql-server"
else
  echo "WARNING: the database is deployed but the job SC_Database_Maintenance was NOT created (see the error above)."
  echo "         Fix the cause, then run: sqlcmd -S $SERVER -U $ADMIN -b -I -x -i $DIR/sql/09_backup_job.sql"
fi
echo "UHIST deployment completed."
