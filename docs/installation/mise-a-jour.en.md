# Updating uHistorian

The update keeps your data, passwords, certificate and settings. uHistorian is stopped for a few minutes and no data is collected during that time. On a virtual machine, take a checkpoint first.

The commands are the same on a computer and on a Raspberry Pi.

1.  Copy the new archive to the machine.

2.  Check what the update would do. This command changes nothing:

    ```bash
    sudo uh-update uhistorian-VERSION.tar.gz --check
    ```

3.  Update:

    ```bash
    sudo uh-update uhistorian-VERSION.tar.gz
    ```

The update makes a safety copy of the database and the programs, installs the new version, applies the database changes, then checks that what worked before still works. **If it fails, the previous version is put back automatically.**

| Option | Effect |
|---|---|
| `--check` | Shows what would be done, without changing anything |
| `--test-rollback` | Tries the update and the return to the previous version |
| `--force` | Allows reinstalling the same version or an older one |

!!! info

    If the `uh-update` command does not exist yet (system installed with one of the first trial kits), extract the new archive and run `sudo ./uhistorian-VERSION/update.sh`.

!!! warning

    Do not switch off the machine during the update. A power cut is the only case where the previous version is not put back automatically.

## Where to find the copies and logs

| | Computer (SQL Server) | Raspberry Pi |
|---|---|---|
| Copy of the programs | `/var/backups/uhistorian-update` | `/var/backups/uhistorian-update` |
| Copy of the database | `/UHist/DATA/SQLBackup` | with the copy of the programs |
| Log | `/var/log/uhistorian-update.log` | `/var/log/uhistorian-update.log` |

The copies of the last two updates are kept. On a Raspberry Pi, the check also waits for a new value to be recorded and shows a warning if none arrives.
