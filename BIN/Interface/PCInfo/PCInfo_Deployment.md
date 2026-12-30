# uHistorian PCInfo Interface: Deployment Guide

| | |
|---|---|
| **Component** | `PCInfo.py` (uHistorian interface) |
| **Purpose** | Reads the host PC parameters (RAM, CPU, disk) and writes them to uHistorian tags |
| **Platform** | Ubuntu, run as a systemd service |
| **Author** | M. Daigle |
| **Revision** | 30 NOV 2026 |

Items marked **(adapt)** are placeholders: set them to match your installation.

---

## 1. Overview

`PCInfo.py` runs a cycle every **60 seconds**:

1. Reads RAM usage (%), CPU usage (%) and the disk usage of `/` (GB) with `psutil` / `shutil`.
2. Updates the matching tags in the uHistorian database through the view `vwTagSnapShot_Tags`, using the **`InstrumentTag`** column as the key.
3. Commits all updates in a single transaction (all-or-nothing). On error it rolls back, tries to re-open the DB connection, and logs the error.

The interface only updates the **snapshot** values. The tag creation script (section 4) defines how the values are archived (`ArchiveRate`).

```
PCInfo.py ──► UHistLib (pyodbc) ──► SQL Server [UHIST]
   │                                   └─ vwTagSnapShot_Tags (UPDATE by InstrumentTag)
   └─ psutil / shutil  (RAM, CPU, disk "/")
```

## 2. Prerequisites

| Item | Detail |
|---|---|
| OS | Ubuntu with systemd |
| Python | Python 3, same environment as the other uHistorian interfaces |
| Python packages | `psutil`, `pyodbc`, `schedule`, `colorama`, `progress` (the last four are imported by `UHistLib`) |
| uHistorian libraries | `/UHist/BIN/Lib` must contain `UHistLib.py`, `Config.py` and `TextLib.py` |
| Database | SQL Server database `UHIST` reachable with the connection string defined in `Config.py` (`strConnectString`) |
| Tables / views | `Tags`, `vwTagSnapShot_Tags`, `MessageLog` |

Install the missing packages in the same Python environment as the other interfaces, for example:

```bash
pip install psutil schedule colorama progress pyodbc
```

## 3. Files

| File | Location | Role |
|---|---|---|
| `PCInfo.py` | `/UHist/BIN/` **(adapt)** | The interface |
| `Create_PCInfo_Tags.sql` | Run once on the DB server | Creates the 6 tags |
| `UHistLib.py`, `Config.py`, `TextLib.py` | `/UHist/BIN/Lib` | uHistorian libraries (not modified by this deployment) |
| `pcinfo.service` | `/etc/systemd/system/` | systemd unit (section 5) |

## 4. Create the tags in the database

Run `Create_PCInfo_Tags.sql` once (SSMS, `sqlcmd` or equivalent). The script starts with `USE [UHIST]` and inserts 6 rows in `dbo.Tags`.

### 4.1 Tags created by the script

| TagName | InstrumentTag | Description | Unit | Type | Archive rate | Written by |
|---|---|---|---|---|---|---|
| `UH:UTIL:pctRAM.pv` | `PC_pctRAM` | RAM usage (%) | (none) | Interface (`TagType` 3) | 30 | `PCInfo.py` |
| `UH:UTIL:pctCPU.pv` | `PC_pctCPU` | CPU usage (%) | (none) | Interface (`TagType` 3) | 30 | `PCInfo.py` |
| `UH:UTIL:DISKUtilisation.pv` | `PC_usedDisk` | Disk used | GO (GB) | Interface (`TagType` 3) | 30 | `PCInfo.py` |
| `UH:UTIL:DISKTotal.pv` | `PC_totalDisk` | Total disk size | GO (GB) | Interface (`TagType` 3) | 30 | `PCInfo.py` |
| `UH:DISKFree.pv` | `PC_freeDisk` | Free disk space | GB | Interface (`TagType` 3) | 30 | `PCInfo.py` |
| `UH:UTIL:DISKPctUtilisation.pv` | (none) | Disk usage (%) | Pct | Calculated (`TagType` 2) | 300 | uHistorian calculation engine |

Common settings: `DataType` = `FLOAT32`, `DeadBand` = 1, `DisplayDigits` = 1, `ScanState` = 1.

`UH:UTIL:DISKPctUtilisation.pv` is **not written by `PCInfo.py`**. It is a calculated tag with the equation:

```
#UH:UTIL:DISKUtilisation.pv# / #UH:UTIL:DISKTotal.pv# * 100
```

It only updates if the uHistorian calculation service is running.

### 4.2 Notes on the creation script

- The script has **no existence check**. Running it twice inserts the rows twice (or fails, if `TagName` is unique). Run it once per database.
- If the same PC name must appear in several uHistorian databases, run the script on each one.

### 4.3 Verify the tags

```sql
SELECT TagName, InstrumentTag, Value, TimeStamp
FROM vwTagSnapShot_Tags
WHERE InstrumentTag LIKE 'PC[_]%';
```

Before the first run of the interface, `Value` / `TimeStamp` are empty or `NULL`.

## 5. Install the service

### 5.1 Copy the script

```bash
sudo cp PCInfo.py /UHist/BIN/PCInfo.py        # (adapt)
```

### 5.2 Test from the console

The `-v` argument turns on console messages (`writeMessage` prints nothing without it):

```bash
cd /UHist/BIN                                   # (adapt)
python3 PCInfo.py -v
```

Expected: the startup banner, then the RAM, CPU and disk values, then `>>> Data write to DB <<<<`, repeated every 60 seconds. Stop with `Ctrl+C`.

### 5.3 systemd unit

Create `/etc/systemd/system/pcinfo.service` (adapt the user, paths and Python interpreter to match your other uHistorian services):

```ini
[Unit]
Description=uHistorian PCInfo interface
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=<service user>                              # (adapt)
WorkingDirectory=/UHist/BIN                      # (adapt)
ExecStart=/usr/bin/python3 /UHist/BIN/PCInfo.py  # (adapt) add " -v" to get console output in the journal
Environment=PYTHONUNBUFFERED=1
Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
```

### 5.4 Enable and start

```bash
sudo systemctl daemon-reload
sudo systemctl enable pcinfo.service
sudo systemctl start pcinfo.service
systemctl status pcinfo.service
```

## 6. Verification

1. **Service state**: `systemctl status pcinfo.service` shows `active (running)`.
2. **Tag values**: re-run the query from section 4.3. `Value` and `TimeStamp` update every 60 seconds.
3. **Calculated tag**: `UH:UTIL:DISKPctUtilisation.pv` receives a value once the calculation engine runs (archive rate 300 s).
4. **Logs**: see section 7.

## 7. Logs and monitoring

| Source | What it contains |
|---|---|
| Console / `journalctl -u pcinfo -f` | Normal messages, only if the service runs with `-v` |
| Log file `UHistLib_YYYY-MM-DD.log` | Errors and warnings (directory set by `strLogDir` in `Config.py`) |
| Table `MessageLog` | Errors, with `AppName = 'PCInfo'` and `MessageCode = 2` |

Last errors in the database:

```sql
SELECT TOP 20 TimeStamp, MessageLog
FROM MessageLog
WHERE AppName = 'PCInfo'
ORDER BY TimeStamp DESC;
```

## 8. Troubleshooting

| Symptom | Probable cause | Action |
|---|---|---|
| No error, tags never change | Service not running, or wrong `InstrumentTag` | `systemctl status`; compare the tags with section 4.3 |
| `Tag not found: PC_xxx` in the log | The tag is missing in `Tags` | Create the tag in `Tags`, or remove it from the script |
| `module 'UHistLib' has no attribute 'dBase'` | DB connection never opened | Check `Config.py` / `strConnectString`; the script calls `SetDBConnection()` at startup if needed |
| Repeated pyodbc errors | SQL Server down or unreachable | The interface retries and re-opens the connection every cycle. Check the DB server and ODBC driver |
| `ModuleNotFoundError` | Missing Python package | Install it (section 2) in the interpreter used by `ExecStart` |
| First CPU value is 0 | Normal on the very first reading | The script primes the counter at startup, so the first written value is already valid |
| No console output under systemd | Service started without `-v` | Add `-v` to `ExecStart` |

## 9. Behavior notes

- Disk values are measured on the **root file system (`/`)** only, in GB with 1 decimal (matches `DisplayDigits` = 1).
- The tag timestamp is set by SQL Server (`FORMAT(GETDATE(),'yyyy-MM-dd HH:mm:ss')`), so it does not depend on the OS locale.
- The cycle period is `intScheduleTime` (60 s) in `PCInfo.py`.
- The `Signal` column is not written. Only `Value` and `TimeStamp` are updated.

## 10. Uninstall

```bash
sudo systemctl stop pcinfo.service
sudo systemctl disable pcinfo.service
sudo rm /etc/systemd/system/pcinfo.service
sudo systemctl daemon-reload
```

Then delete the 6 tags from the uHistorian configuration. Their history is kept or removed according to your archive policy.
