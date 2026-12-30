# uHistorian — OpenWeather Interface: Deployment Guide

| | |
|---|---|
| **Document version** | 1.0 (draft) |
| **Date** | November 30, 2026 |
| **Component** | `OpenWeather.py` (Ubuntu service) |
| **Database** | `UHist` (SQL Server) |

---

## 1. Overview

The OpenWeather interface retrieves the current weather conditions of the site from the online [OpenWeather](https://openweathermap.org) service and writes them into 7 uHistorian tags.

```
 OpenWeather API  ──HTTPS──►  OpenWeather.py  ──ODBC──►  SQL Server (UHist)
 (data/2.5/weather)           Ubuntu service              ConfigMain  (read)
                              (300 s cycle)               vwTagSnapShot_Tags (write)
                                                          MessageLog  (errors)
```

How it works:

1. At startup, the script opens the SQL Server connection and reads `Latitude`, `Longitude` and `OpenWeatherAPIKey` from `ConfigMain`.
2. Every 300 seconds, it queries the OpenWeather API for these coordinates (metric units).
3. If the timestamp provided by OpenWeather is newer than the one of the `OW_Temp` tag, it updates the 7 tags in a single transaction. Otherwise it does nothing.
4. OpenWeather refreshes its data about every 10 minutes, so one cycle out of two normally produces no write.

---

## 2. Delivered files

| File | Destination | Role |
|---|---|---|
| `OpenWeather.py` | `/UHist/BIN/` | Interface (version 2, reviewed) |
| `OpenWeather.service` | `/etc/systemd/system/` | systemd unit |
| `Create_OpenWeather_Tags.sql` | run once on `UHist` | Creates the 7 tags |
| `UHistLib.py`, `Config.py`, `TextLib.py` | `/UHist/BIN/Lib/` | uHistorian libraries (already in place) |

---

## 3. Tags created

| InstrumentTag | TagName | Description | Unit | OpenWeather source | Conversion | ArchiveRate |
|---|---|---|---|---|---|---|
| `OW_Temp` | `UH:OW_TemperatureActuelle.ev` | Current temperature | C | `main.temp` | — | 30 |
| `OW_TempMin` | `UH:OW_TemperatureMin.ev` | Minimum temperature | C | `main.temp_min` | — | 30 |
| `OW_TempMax` | `UH:OW_TemperatureMax.ev` | Maximum temperature | C | `main.temp_max` | — | 30 |
| `OW_Humidity` | `UH:OW_HumiditeRelative.ev` | Current humidity | Pct | `main.humidity` | — | 300 |
| `OW_Pressure` | `UH:OW_PressionAtm.ev` | Current atmospheric pressure | kPa | `main.pressure` | hPa ÷ 10 | 300 |
| `OW_WindSpeed` | `UH:OW_VitesseVent.ev` | Current wind speed | kph | `wind.speed` | m/s × 3.6 | 300 |
| `OW_WindDir` | `UH:OW_DirectionVent.ev` | Current wind direction | degree | `wind.deg` | — | 300 |

Notes:

- The script finds each tag by its `InstrumentTag`: do not change it in the database.
- According to OpenWeather's documentation, `temp_min` and `temp_max` of this endpoint are the extremes currently observed in the area, **not** the minimum and maximum of the day.
- Calm wind may have no direction (`wind.deg` missing): the `OW_WindDir` tag is then not updated.

---

## 4. Prerequisites

### 4.1 Ubuntu server

- Python 3.8 or newer.
- Microsoft ODBC driver for SQL Server and `unixodbc` (already in place if other uHistorian interfaces run on this server: `odbcinst -q -d`).
- Python modules: `requests`, `schedule`, `pyodbc`, `colorama`, `progress`.

```bash
sudo apt update
sudo apt install -y python3 python3-pip unixodbc
pip3 install requests schedule pyodbc colorama progress
```

> On Ubuntu 23.04 and newer, `pip` refuses system-wide installs (PEP 668). Use a virtual environment, or add `--break-system-packages`. With a virtual environment, replace `/usr/bin/python3` with the venv's Python in `ExecStart` of `OpenWeather.service`.

### 4.2 Network

| Direction | Destination | Port |
|---|---|---|
| Outbound | `api.openweathermap.org` | 443 (HTTPS) |
| Outbound | SQL Server host | 1433 (or configured port) |

### 4.3 OpenWeather account

- A free account on openweathermap.org is enough.
- The free plan allows 60 calls per minute and 1,000,000 per month. At 300 s, the interface makes 288 calls per day.
- A new key can take some time (up to a few hours) before it becomes active.

### 4.4 SQL rights of the account used by uHistorian

| Object | Right |
|---|---|
| `ConfigMain` | SELECT |
| `vwTagSnapShot_Tags` | SELECT, UPDATE |
| `MessageLog` | INSERT |

---

## 5. Deployment procedure

### Step 1 — Get and test the API key

Replace `<LAT>`, `<LON>` and `<KEY>`:

```bash
curl "https://api.openweathermap.org/data/2.5/weather?lat=<LAT>&lon=<LON>&units=metric&appid=<KEY>"
```

A JSON answer containing `main`, `wind` and `dt` confirms the key is active. A `401` answer means the key is invalid or not yet activated.

### Step 2 — Configure `ConfigMain`

```sql
USE [UHist];
UPDATE ConfigMain
SET Latitude = <LAT>,
    Longitude = <LON>,
    OpenWeatherAPIKey = '<KEY>';   -- no leading/trailing space
```

The table normally contains a single row. Check with `SELECT * FROM ConfigMain`.

### Step 3 — Create the tags

Run `Create_OpenWeather_Tags.sql` on the `UHist` database (SSMS, or `sqlcmd`). Run it only once: the script is not protected against duplicates.

Check (7 rows expected):

```sql
SELECT TagID, TagName, InstrumentTag, EngUnit, ArchiveRate, ScanState
FROM Tags
WHERE InstrumentTag LIKE 'OW[_]%'
ORDER BY InstrumentTag;
```

### Step 4 — Install the script

```bash
sudo cp OpenWeather.py /UHist/BIN/
sudo chown <service_user>: /UHist/BIN/OpenWeather.py
sudo chmod 640 /UHist/BIN/OpenWeather.py
```

### Step 5 — Console test

```bash
cd /UHist/BIN
python3 OpenWeather.py -v
```

The `-v` parameter enables the display. Expected result:

- the "UHistorian OpenWeather Interface" banner;
- `DB Connection successful...`;
- latitude, longitude and masked key (`OpenWeather API Key: ****xxxx`);
- timestamp, temperatures, humidity, pressure, wind;
- `>>> Data write to DB <<<<` on the first run.

Stop with `Ctrl-C` (clean shutdown, connection closed).

### Step 6 — Install the service

Adjust `User`, `Group` and the paths in `OpenWeather.service`, then:

```bash
sudo cp OpenWeather.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now OpenWeather.service
```

### Step 7 — Validation

```bash
systemctl status OpenWeather.service
journalctl -u OpenWeather.service -f
```

```sql
SELECT TagName, InstrumentTag, Value, TimeStamp
FROM vwTagSnapShot_Tags
WHERE InstrumentTag LIKE 'OW[_]%'
ORDER BY InstrumentTag;
```

The 7 tags must have a value and a recent `TimeStamp`. This `TimeStamp` is the OpenWeather measurement time; it moves forward about every 10 minutes.

---

## 6. Operation

### 6.1 Common commands

```bash
sudo systemctl start|stop|restart OpenWeather.service
systemctl status OpenWeather.service
journalctl -u OpenWeather.service --since "1 hour ago"
```

### 6.2 Where to find errors

| Location | Content |
|---|---|
| `journalctl -u OpenWeather.service` | Errors (always); detailed messages only with `-v` |
| `UHistLib_YYYY-MM-DD.log` file in `strLogDir` (defined in `Config.py`) | Errors |
| `MessageLog` table (`AppName = 'SCOpenWeather'`, code 3) | OpenWeather call errors, the same error at most once per hour |

```sql
SELECT TOP 20 * FROM MessageLog
WHERE AppName = 'SCOpenWeather'
ORDER BY TimeStamp DESC;
```

### 6.3 Behavior on failure

| Situation | Behavior |
|---|---|
| Database unavailable at startup | The script exits (code 1), systemd restarts it after 15 s, with no retry limit |
| SQL connection lost while running | Error logged, automatic reconnection at the next cycle |
| Internet or OpenWeather unavailable | Error logged, new attempt at the next cycle (5 min) |
| Incomplete OpenWeather answer (e.g. calm wind) | Missing values are skipped, the others are written |
| Error during the write | Rollback: no tag is left half-updated |

### 6.4 Adjustable parameters

| Parameter | Where | Current value |
|---|---|---|
| Latitude, longitude, API key | `ConfigMain` table (read at startup: restart the service after a change) | — |
| Polling interval | `INT_SCHEDULE_TIME` in `OpenWeather.py` | 300 s |
| Network timeouts | `HTTP_TIMEOUT` | 5 s (connect), 10 s (read) |
| Verbose mode | `-v` argument in `ExecStart` | disabled |

---

## 7. Troubleshooting

| Symptom | Probable cause | Action |
|---|---|---|
| The service restarts in a loop | Database unreachable, or incomplete `ConfigMain` (empty latitude, longitude or key) | `journalctl -u OpenWeather.service`, check `ConfigMain` and the SQL connection |
| `OpenWeather HTTP 401` | Invalid key, not yet activated, or extra space in the database | Test with `curl`, fix `OpenWeatherAPIKey` |
| `OpenWeather HTTP 429` | Quota exceeded | Increase `INT_SCHEDULE_TIME`, make sure only one instance is running |
| `WARNING: tag OW_... not found` | Tags not created (or no row in `TagSnapshot`) | Step 3 |
| Frozen values, no error | OpenWeather has not published a new measurement | Normal: one update about every 10 min |
| `OW_WindDir` not updated | Calm wind, OpenWeather omits the direction | Normal |
| Nothing in `journalctl` | Output not flushed, or non-verbose mode | `Environment=PYTHONUNBUFFERED=1`; add `-v` to debug |
| SQL error 109 when creating the tags | Number of columns differs from the number of values in the `INSERT` | See section 9 |

---

## 8. Security

- The API key is stored **in clear text** in `ConfigMain.OpenWeatherAPIKey`. Encryption is planned for later. Until then, restrict access to this table.
- The key never appears in full in the logs: only the last 4 characters are shown, and error text is filtered.
- Exchanges with OpenWeather use HTTPS.
- The service runs under a dedicated user, without administrative rights.
- The script's SQL queries are parameterized.

---

## 9. Points to validate before production

Observations made while reviewing `Create_OpenWeather_Tags.sql`:

1. **Columns and values do not match.** The `INSERT` column list has 31 columns, starting with `[TagGUID]`, but each `VALUES` clause has only 30: the first value (`UH:OW_...ev`) corresponds to `TagName`. As is, SQL Server rejects the script (error 109). Remove `[TagGUID]` from the list, or add `NEWID()` as the first value, depending on the column definition.
2. **`DataSource` not set.** The script fills `TagType` (5), but the current library (`CreateTag()`) writes the same value into `Tags.[DataSource]`. Check that `DataSource` has a correct value for these tags.
3. **`TotalSourceTagID = 933`** on `OW_Temp` and `OW_TempMin` (the other tags have `NULL`). Probably left over from a copied tag: identifier 933 may not exist, or may point to another tag, on another installation.
4. **`ArchiveRate`** is 30 for the 3 temperature tags and 300 for the others, while the data only changes about every 10 minutes. Confirm this is intended.
5. **Script cannot be rerun.** No protection against duplicates. Add `IF NOT EXISTS (SELECT 1 FROM Tags WHERE InstrumentTag = 'OW_Temp')` before each `INSERT` if the script must be rerunnable.
6. **Time zone.** `OpenWeather.py` converts the timestamp to the local time of the Ubuntu server. Check that this is the same convention as the other interfaces.

---

## 10. Rollback

```bash
sudo systemctl disable --now OpenWeather.service
sudo rm /etc/systemd/system/OpenWeather.service
sudo systemctl daemon-reload
```

Do not delete the tags if you want to keep the history already archived. If you must, back up the database first and check the dependencies (history, notifications, screens).

---

## 11. Revision history

| Version | Date | Changes |
|---|---|---|
| 1.0 | 2026-11-30 | First version: reviewed interface (HTTPS, parameterized SQL, single transaction, reconnection, logging, clean shutdown), systemd unit, deployment procedure |
