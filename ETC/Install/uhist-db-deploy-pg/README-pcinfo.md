# First service on PostgreSQL: PCInfo

`Config.py` chooses the engine with `UHIST_DB_ENGINE` (`sqlserver` by default, or
`postgresql`). The SQL Server service `uhpcinfo` keeps running unchanged; this trial
runs the `PCInfo.py` of this working copy by hand.

    sudo apt install -y odbc-postgresql
    ./deploy.sh                      # new database uhist_proto
    sudo ./add_service_account.sh    # role uhdb_service, password in /etc/uhistorian/pgsql
    ./test/run_pcinfo.sh             # Ctrl+C to stop

`sql/06_services.sql` adds `messagelog` and the five PCInfo tags.
