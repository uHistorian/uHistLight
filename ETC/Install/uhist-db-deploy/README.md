# UHIST database deployment

New installation of the uHistorian database on SQL Server 2022 or later, on Ubuntu.
It stops if the `UHIST` database, a `uhdb_` login or a secret file already exists.

## Run

Apache (group `www-data`) and `mssql-tools18` must be installed.

    sudo ./deploy.sh -S localhost -U sa -C

Use `-C` only with a self-signed certificate. Run it on the machine that hosts the web site
and the services, because the secret files are created locally.

If a step fails, fix the cause, remove what was created (new installation only) and start again:

    DROP DATABASE IF EXISTS UHIST;
    DROP LOGIN uhdb_admin;  DROP LOGIN uhdb_web;  DROP LOGIN uhdb_rest;  DROP LOGIN uhdb_service;
    EXEC msdb.dbo.sp_delete_job @job_name = N'SC_Database_Maintenance';

Also delete the secret files:

    sudo rm -f /etc/uhistorian/web/django_secret_key /etc/uhistorian/sql/uhdb_*

## Secret files

| File | Content | Owner, mode |
|---|---|---|
| `/etc/uhistorian/sql/uhdb_web` | `uhdb_web` password | `root:www-data`, 640 |
| `/etc/uhistorian/web/django_secret_key` | Generated Django `SECRET_KEY` | `root:www-data`, 640 |
| `/etc/uhistorian/sql/uhdb_admin` | `uhdb_admin` password | `root:root`, 600 |
| `/etc/uhistorian/sql/uhdb_rest` | `uhdb_rest` password | `root:root`, 600 |
| `/etc/uhistorian/sql/uhdb_service` | `uhdb_service` password | `root:root`, 600 |
| `/etc/uhistorian/sys/` | Created empty, for system secrets | `root:root`, 700 |

The `sa` password is not saved.

`sql/` is created with mode 700. `uhist-web-deploy/deploy_uhistorian_web.sh`, run afterwards, lets the web account
enter it and sets `uhdb_web` and `django_secret_key` to `root:uhsecrets`, 640.

## Files

| File | Content |
|---|---|
| `sql/00_precheck.sql` | Version, sysadmin, "database, logins and job do not exist" checks |
| `sql/01_database.sql` | Database (default file locations, SIMPLE recovery) |
| `sql/02_logins.sql` | `uhdb_admin`, `uhdb_web`, `uhdb_rest`, `uhdb_service`, role `db_config` |
| `sql/03_schema.sql` | Tables (including Django), views, indexes, constraints |
| `sql/04_procedures.sql` | Stored procedures |
| `sql/05_triggers.sql` | Enabled triggers |
| `sql/06_permissions.sql` | EXECUTE on the `dbo` schema for the four accounts |
| `sql/07_base_data.sql` | Reference data, neutral configuration, 2 demo tags |
| `sql/08_verify.sql` | Object counts (from the scripts above) and row counts (from `07_base_data.sql`) |
| `sql/09_backup_job.sql` | SQL Agent job `SC_Database_Maintenance` (nightly at 00:30) |

## Accounts

| Login | Roles | Extra |
|---|---|---|
| `uhdb_admin` | db_datareader, db_datawriter, db_config | EXECUTE on the `dbo` schema |
| `uhdb_web` | db_datareader, db_datawriter | EXECUTE on the `dbo` schema |
| `uhdb_rest` | db_datareader | EXECUTE on the `dbo` schema |
| `uhdb_service` | db_datareader, db_datawriter | EXECUTE on the `dbo` schema |


## After the deployment

1. Update the applications to the new locations:
   - Django `settings.py`: use the login `uhdb_web` and read its password from
     `/etc/uhistorian/sql/uhdb_web` (formerly `db_password`).
   - Services: use the new login names in `Config.py` and, in each unit file, for example
     `LoadCredential=uhdb_service:/etc/uhistorian/sql/uhdb_service`.
2. The Django tables already exist, so record the migrations without running them, then create the administrator:

        python manage.py migrate --fake
        python manage.py createsuperuser

3. Enter the site, contact, e-mail and interface (MQTT, OpenWeather) settings in the web configuration pages.

## Backup job

`SC_Database_Maintenance` runs daily at 00:30: `DBCC CHECKDB` (physical only), index reorganize and rebuild,
statistics, purge of the `msdb` history older than 30 days, then a full backup to
`/UHist/DATA/SQLBackup/UHIST_<yyyymmdd>.bak` (the path is fixed in `YY_DB_BACKUP`).

- SQL Server Agent must be enabled: `sudo /opt/mssql/bin/mssql-conf set sqlagent.enabled true`, then
  `sudo systemctl restart mssql-server`.
- `deploy.sh` creates the folder (owner `mssql`) when SQL Server runs on the same machine.
- If only the job fails, the database stays deployed; run `sql/09_backup_job.sql` again after the fix.

## Differences from the source database

`03_schema.sql`, `04_procedures.sql`, `05_triggers.sql` and `07_base_data.sql` were regenerated from the live
database on 2026-12-23, except for the following points:

- `sc_TestCalc` and `sc_TestCalcWrapper` are **not created**: the web site no longer uses them, and they run
  `xp_cmdshell` with the equation in the command line (command injection).
- `trg_SensorType_AppUser` keeps the recursion guard (`TRIGGER_NESTLEVEL`), which is missing in the source database.
- All four accounts get EXECUTE on the `dbo` schema (`06_permissions.sql`); the remaining procedure-by-procedure
  grants to `uhdb_web` are not reproduced.
- `07_base_data.sql` has only reference data, neutral configuration and the 2 demo tags. Interface instances
  (`DataSourceInstance`), user tags and groups, contacts, accounts, measurements and the digital set `Couleurs`
  are left out. Personal data and SMTP credentials are blank. API keys and tokens have no column in the database.
- `Tags` and `DigitalSetState` identities are reseeded after the data load.

## Known issues kept as in the source

- Tags created by `sc_insertNewSensor` / `sc_getSensorMaxiIO` have no `DataSource`, so `vwTagsList` (inner join) hides them.
- Triggers `insertTags` and `deleteTags` fail when several rows are inserted or deleted in one statement.
