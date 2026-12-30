# Backup and restore

## Raspberry Pi (PostgreSQL)

Every night at 00:30, uHistorian copies the database, checks its integrity and does its maintenance. The copies go:

- to the Pi, in `/var/backups/uhistorian` (the last 2);
- to the USB key prepared for uHistorian (7 daily and 4 weekly copies, **encrypted**).

The key is used only during the task: you can unplug it the rest of the time and rotate several keys. The result of each backup appears on the [Messages](../configuration/messages.md) page (program *Backup*); if it fails, the contacts who receive error messages are warned.

Run the commands from the `ETC/Install/uhist-db-deploy-pg` folder of the installation:

| Command | Effect |
|---|---|
| `sudo bash backup.sh format /dev/sdX` | Prepares a USB key: **erases it** (asks for confirmation) |
| `sudo bash backup.sh install` | Sets up the nightly task and the passphrase |
| `sudo bash backup.sh now` | Makes a backup immediately |
| `sudo bash backup.sh status` | Next run, last results and available copies |
| `sudo bash backup.sh restore [FILE]` | Restores into a separate database, `uhist_restore`, without touching the one in service |
| `sudo bash backup.sh replace [FILE]` | Restores and puts the copy into service (asks for confirmation); the previous database is kept under another name |
| `sudo bash backup.sh remove` | Removes the task; the copies are kept |

Without a file name, the newest copy is used.

!!! warning

    Keep the passphrase somewhere other than the Pi (password manager). Without it, the copies on the USB key cannot be read.

!!! info

    The copies do not contain the OpenWeather key or the Telegram and Pushover tokens.

## Computer (SQL Server)

The SQL Server Agent job **SC_Database_Maintenance** runs every night at 00:30: database check, index and statistics maintenance, then a full copy to:

```
/UHist/DATA/SQLBackup/UHIST_<yyyymmdd>.bak
```

!!! warning

    These copies are **not purged automatically** and stay on the same disk as the database. Copy them elsewhere regularly and delete the oldest ones so the disk does not fill up.

Restore with the usual SQL Server tools.
