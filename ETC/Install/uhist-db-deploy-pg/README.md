# uHistorian on PostgreSQL: prototype (tags and archiving)

Goal: check that the archiving behaviour of the SQL Server triggers can be reproduced on PostgreSQL,
before porting the rest. Status: prototype, not usable by the applications yet.

## Run

    sudo apt install -y postgresql
    ./deploy.sh                  # creates database uhist_proto, refuses if it exists
    sudo -u postgres psql -X -q -d uhist_proto < test/test_archiving.sql

Remove it with `sudo -u postgres dropdb uhist_proto`.

## Compare with SQL Server (test VM)

    cd test
    SQLCMDPASSWORD="$(sudo cat /etc/uhistorian/sql/uhdb_admin)" \
      /opt/mssql-tools18/bin/sqlcmd -C -S localhost -U uhdb_admin -d UHIST -i compare_sqlserver.sql

Expected: `ZZ_DB` 8, 10, 11.5; `ZZ_RATE` 5, 7; `ZZ_STEP` 100, 100, 105 (row order may differ).
Since the 26DEC2026 fix, SQL Server shows 5 (the UTC offset) on every row and accepts the second check.

## Contents

Tables `tags`, `tagsnapshot`, `tagdata`, `taggroup`, `taggrouptag`, `configmain` (partial),
view `vwtagsnapshot_tags`, and the tag triggers.

## Deliberate differences with SQL Server

| Topic | PostgreSQL prototype |
|---|---|
| Archived `TimeStampUTC` | Matches the archived sample. Same in SQL Server since the 26DEC2026 fix. |
| First write of a step-change tag | No "old value" row. Same in SQL Server since the 26DEC2026 fix. |
| Multi-row updates | Every row is processed (the SQL Server triggers read a single row). |
| `TagData.RecID` | Sequential number instead of a random GUID. |
| `bit` columns | `smallint`, so existing `=1` / `=0` tests keep working. |

Names (`tagname`) use `citext`: they ignore case when compared with a literal or a parameter from
psycopg or pyodbc (checked with both), but not with a value typed `text` inside SQL or PL/pgSQL.

Not included yet: foreign keys to data sources and sensors, accounts and permissions, retention, backup.
