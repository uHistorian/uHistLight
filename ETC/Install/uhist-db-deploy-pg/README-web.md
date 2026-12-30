# Web site on PostgreSQL (prototype)

Same Django site as with SQL Server, selected with `UHIST_DB_ENGINE=postgresql`.
It runs with Django's test server on port 8000: for trials on a local network only,
never for production (no HTTPS, no Apache).

## Install and run

On a Raspberry Pi where `setup_pi.sh` has been run:

    cd ~/uhist-pi/ETC/Install/uhist-db-deploy-pg
    bash web.sh setup     # packages (WEB/venv), web tables, account uhdb_web
    bash web.sh user      # user name, email and password of your choice
    bash web.sh run       # Ctrl+C to stop

`setup` keeps the existing tags and data. Passwords and the Django secret key are
generated in `/etc/uhistorian` and never displayed. `sudo` is used to create them,
to create the database account and to read them when the server starts.

The warning about "unapplied migrations" is expected: the tables come from the SQL
scripts. Do not run `manage.py migrate`.

## Run as services (start at boot)

After the steps above, and once the programs started by hand are stopped:

    cd ~/uhist-pi/ETC/Install/uhist-db-deploy-pg
    sudo bash services.sh install    # also after an update: recreates and restarts
    bash services.sh status
    sudo bash services.sh remove     # the database is kept

`uhpg-pcinfo`, `uhpg-calc`, `uhpg-web`, `uhpg-notif` (Notification), `uhpg-watchdog` and
`uhpg-totalizer` run as the account that installed them.
systemd hands them the passwords (`LoadCredential`); the files stay readable by root
only. Messages: `journalctl -u uhpg-calc -f` (or `-pcinfo`, `-web`). The web service
still uses Django's test server: local network only.

## State

| Page | State |
|---|---|
| Login, tags (list, search, create, change, delete), equation test | tested |
| Trends: create, save, delete a display, chart, CSV and Excel export | tested |
| Tag groups: create, rename, delete, add and remove tags | tested |
| Messages: list, filters, detail | tested |
| Events: list, filters, detail and change | tested; written by `uhpg-notif` |
| Notifications: create, change, delete; conditions and contacts | tested; sent by `uhpg-notif` |
| Parameters: Site, Email, WatchDog, Contacts, Digital State | tested |
| Parameters: interfaces (Open Weather, MQTT) | tested; installed by `interfaces.sh` |
| Parameters: services | tested with a stand-in for systemd; installed by `interfaces.sh` |
| Devices | tested |

`uhpg-notif` sends the e-mails with the settings of the Email page (SMTP port 465, 587
or 25) and writes the events. A message that cannot be sent is listed on the Messages
page. Telegram and Pushover need their token in `/etc/uhistorian/telegram/bot_token` or
`/etc/uhistorian/pushover/app_token`, then `sudo bash services.sh install`.

`uhpg-watchdog` checks every minute that the devices (MQTT...) and the tags (data sources
all but NotAssigned) are updated, and that Totalizer did its last computation of its tags, with the settings of the WatchDog page: the
frequency is both the allowed silence and the minimum delay between two messages. One
message lists all the devices and tags in fault.
The contacts with "send error mail" receive it. `uhpg-totalizer` computes the tags of
data source Totalizer every 30 seconds; the daily, monthly and yearly resets happen at
midnight, and only if the service is running then. `sql/12_watchdog_totalizer.sql` adds
their table and view; `web.sh setup` applies it to an existing database.

## Backup and maintenance

`backup.sh` does what the SQL Server Agent job does: every night at 00:30, a copy of the
database, checked, then the integrity check, statistics, and once a month the indexes.

    lsblk -dpo NAME,SIZE,MODEL,TRAN                 # name of the USB key
    sudo bash backup.sh format /dev/sdX             # ERASES the key, asks first
    sudo bash backup.sh install                     # passphrase, nightly task
    sudo bash backup.sh now
    sudo bash backup.sh status

- On the Pi: the last 2 copies, in `/var/backups/uhistorian`. On the key: 7 daily and 4
  weekly copies, encrypted (GnuPG, AES-256). Without the passphrase they are lost.
- The key is mounted during the task only. Several keys can be prepared and alternated.
- An error is listed on the Messages page and sent to the contacts of WatchDog.
- `sudo bash backup.sh restore` restores the newest copy into `uhist_restore`, next to the
  database in service; `replace` then puts it in service and keeps the previous database.
- New Pi: `setup_pi.sh`, `web.sh setup`, then `backup.sh replace` with the key plugged in.
- Not in the copies: `/etc/uhistorian` (tokens, MQTT and OpenWeather secrets).

## Apache and HTTPS

`sudo bash apache.sh install` serves the web site and the REST API on port 443 (mod_wsgi),
redirects port 80, and stops `uhpg-web` and `uhpg-rest` once Apache answers. Add
`--alt NAME` for another name or address of the Pi (VPN).

- The certificate `/etc/ssl/uhistorian/uhistorian.crt` is self-signed, valid 820 days (iOS
  refuses more than 825). `sudo bash apache.sh cert` makes a new one: before it expires, or
  after a change of address. Install it again on the clients.
- After an update, `sudo bash services.sh install` also refreshes Apache.
- `sudo bash apache.sh remove` goes back to ports 8000 and 3333.
- Errors: `sudo tail /var/log/apache2/uhistorian_error.log`.

## REST API

`web.sh setup` adds the view (`sql/13_rest.sql`), the packages (`WEB/requirements-rest-pg.txt`)
and the account `uhdb_rest`, which can only read the tags, check a password and switch a
notification on or off. `services.sh install` starts `uhpg-rest`: the same `REST.py`
as with SQL Server, on port 3333. Flask's own server, without HTTPS: local network only.

    curl -s -X POST http://localhost:3333/login -H 'Content-Type: application/json' \
         -d '{"username":"...","password":"..."}'

## Services section

`sudo bash interfaces.sh` shows the "Services uHistorian" section: state of the services
of `uhist-services.list` (`uhpg-pcinfo`, `uhpg-calc`, `uhpg-notif`, `uhpg-watchdog`,
`uhpg-totalizer`, `uhpg-rest`, `mosquitto`), with start, restart,
stop and disable. To change the list, edit that file and run `interfaces.sh` again.

## Update an existing installation

Extract the new archive over `~/uhist-pi`, then run `bash web.sh setup` again: it
adds the missing tables and keeps the data. Then, if the services are installed,
run `sudo bash services.sh install` again to restart them. The trend page draws only archived
values: the services (or `test/run_pcinfo.sh` and `test/run_calc.sh`) must be running.

## How it works

- `WEB/UHist/UHist/pgbackend/base.py`: names are not case sensitive, booleans are
  stored as 0 / 1, "contains" searches ignore case. Models are unchanged.
- `sql/07_web_tables.sql` and `sql/08_web_data.sql`: generated from the SQL Server
  scripts `03_schema.sql` and `07_base_data.sql`.
- `sql/09_messages_events.sql` and `UHist/pgjson.py`: pages Messages and Events.
- `sql/10_notifications_parameters.sql`, `notifications/postgresql.py`: pages
  Notifications and Parameters.
- `sql/09_dataview.sql` and `WEB/UHist/dataview/postgresql.py`: displays of the
  trend page (SQL Server uses `for json path` and stored procedures).
- `WEB/requirements-pg.txt`: web packages with `psycopg`. `requirements.lock` is
  unchanged.

## MQTT interface (step 1: database and program)

`sql/11_mqtt.sql` adds `DataSourceInstance`, `sc_getDevice` and the device triggers;
`web.sh setup` applies it to an existing database. `uhMQTTInterface.py` runs on both
engines.

`sudo bash mosquitto.sh` installs the broker on the Pi (port 1883, password required,
no TLS: local network only) and saves the password for the interface.

`sudo bash interfaces.sh` then shows the "Interface MQTT" section of the Parameters
page: saving an instance creates and starts its service `uhmqtt<InstanceID>`. Leave
the password field empty to keep the one saved by `mosquitto.sh`.

    journalctl -u uhmqtt1 -n 30

With topics `uhist/<device>/<measure>`, the device name is the second section (the first
one when the topic has only two).

Not done yet: the Devices page actions.

## OpenWeather interface

`sudo bash interfaces.sh` also shows the "Interface Open Weather" section. Saving an
active site with the API key creates and starts its service `uhopenweather<InstanceID>`
(tags `<SiteID>:OW_*.pv` are created if "auto create" is checked). The Pi needs Internet
access; times are in the time zone of the Pi (`timedatectl`).

    journalctl -u uhopenweather2 -n 30
