# shellcheck shell=bash
#
# lib/dbupdate_pg.sh - Database updates of the PostgreSQL version (Raspberry Pi):
# the files uhist-db-deploy-pg/updates/YYYY-MM-DD_subject.sql, applied once, in the order
# of their names. The names applied are kept in the table uhschemaupdate.
# Every update file must be safe to run twice.
# Sourced by update.sh and install_pi.sh; needs root and the variable DB.
#
# Modified by     Date         Comments
# M. Daigle       29DEC2026    First version.

# psql as the PostgreSQL administrator. Files are given on standard input, because the
# account postgres cannot read the folder where the kit was extracted.
as_pg() { (cd /tmp && exec runuser -u postgres -- "$@"); }
pg_sql() { as_pg psql -X -q -tA -v ON_ERROR_STOP=1 "$@" < /dev/null; }

db_updates_table() {
    pg_sql -d "${DB}" -c "SET client_min_messages = warning; CREATE TABLE IF NOT EXISTS uhschemaupdate (
        name varchar(200) PRIMARY KEY, appliedat timestamp NOT NULL DEFAULT localtimestamp)"
}

db_updates_list() {  # db_updates_list <folder>: names of the update files
    local f
    for f in "$1"/*.sql; do
        [[ -e "${f}" ]] || continue
        f="${f##*/}"
        [[ "${f}" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}_[A-Za-z0-9_-]+\.sql$ ]] && printf '%s\n' "${f}"
    done
    return 0
}

db_updates_record() {  # db_updates_record <name> (checked by db_updates_list)
    pg_sql -d "${DB}" -c "INSERT INTO uhschemaupdate (name) VALUES ('$1') ON CONFLICT DO NOTHING"
}

db_updates_pending() {  # db_updates_pending <folder>: names not applied yet
    local name done_list=""
    if [[ "$(pg_sql -d "${DB}" -c "SELECT to_regclass('public.uhschemaupdate') IS NOT NULL")" == t ]]; then
        done_list="$(pg_sql -d "${DB}" -c "SELECT name FROM uhschemaupdate")" || return 1
    fi
    while read -r name; do
        grep -qxF "${name}" <<<"${done_list}" || printf '%s\n' "${name}"
    done < <(db_updates_list "$1")
}

db_updates_apply() {  # db_updates_apply <file>
    as_pg psql -X -q -v ON_ERROR_STOP=1 -d "${DB}" < "$1" || return 1
    db_updates_record "${1##*/}"
}

db_updates_mark_all() {  # new database: nothing to apply
    local name names
    mapfile -t names < <(db_updates_list "$1")
    for name in "${names[@]}"; do db_updates_record "${name}"; done
}
