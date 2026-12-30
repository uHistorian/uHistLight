# shellcheck shell=bash
#
# lib/dbupdate.sh - Database updates of the SQL Server installation. Sourced by
# install.sh and update.sh, after lib/common.sh.
#
# One file per change in uhist-db-deploy/updates, named YYYY-MM-DD_subject.sql, applied
# in name order. The table dbo.uhSchemaUpdate records the files already applied.
# RULE: every update file must be safe to run twice (a system installed before this
# table existed runs them all again at its first update).
#
# Modified by     Date         Comments
# M. Daigle       29DEC2026    First version.

db_sa() {  # sqlcmd as 'sa' (the password is read from its file, never shown)
    # Never the standard input of the caller: sqlcmd moves its position, which made a
    # "while read ... done < file" loop start over without end.
    SQLCMDPASSWORD="$(cat "${UH_SECRETS}/sys/sa")" "${SQLCMD}" -S localhost -U sa -C -b -l 30 "$@" < /dev/null
}

db_query() {  # db_query <database> <statement>: values only, one per line
    db_sa -d "$1" -h -1 -W -Q "SET NOCOUNT ON; $2" | tr -d '\r'
}

db_updates_table() {
    db_query UHIST "IF OBJECT_ID(N'dbo.uhSchemaUpdate', N'U') IS NULL
        CREATE TABLE dbo.uhSchemaUpdate (Name nvarchar(200) NOT NULL PRIMARY KEY,
                                         AppliedAt datetime NOT NULL DEFAULT GETDATE());" >/dev/null
}

db_updates_record() {  # db_updates_record <file name>
    db_query UHIST "IF NOT EXISTS (SELECT 1 FROM dbo.uhSchemaUpdate WHERE Name = N'$1')
        INSERT INTO dbo.uhSchemaUpdate (Name) VALUES (N'$1');" >/dev/null
}

# Names of the files of <folder> that are not applied yet. Changes nothing.
db_updates_pending() {  # db_updates_pending <folder>
    local f name applied
    applied="$(db_query UHIST "IF OBJECT_ID(N'dbo.uhSchemaUpdate', N'U') IS NOT NULL
        SELECT Name FROM dbo.uhSchemaUpdate;")" || return 1
    for f in "$1"/*.sql; do
        [[ -e "${f}" ]] || continue
        name="${f##*/}"
        [[ "${name}" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}_[A-Za-z0-9_-]+\.sql$ ]] \
            || { echo "Invalid name of database update: ${name}" >&2; return 1; }
        grep -qxF -- "${name}" <<<"${applied}" || printf '%s\n' "${name}"
    done
}

# Apply one update file and record it.
db_updates_apply() {  # db_updates_apply <file>
    db_sa -I -x -i "$1" || return 1
    db_updates_record "${1##*/}"
}

# New installation: the schema already holds every change, only record the files.
db_updates_mark_all() {  # db_updates_mark_all <folder>
    local f
    db_updates_table || return 1
    for f in "$1"/*.sql; do
        [[ -e "${f}" ]] || continue
        db_updates_record "${f##*/}" || return 1
    done
}
