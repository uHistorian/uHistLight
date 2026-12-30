#################################################################################
#
#   uHistorian to Open Weather online weather service
#
#   Title:      OpenWeather.py
#   By:         M.Daigle
#   Date:       December 23rd, 2020
#
#   Usage:      OpenWeather.py [-v] <InstanceID>
#
#               InstanceID is DataSourceInstance.InstanceID (DataSource 6, OpenWeather).
#               One instance = one weather site. The settings come from the JSON in
#               DataSourceInstance.Config, edited on the Django Parameters page:
#                 {"schema": 1, "site_id": "VALDAVID", "latitude": 46.03,
#                  "longitude": -74.21, "interval_s": 300, "auto_create_tags": true}
#               Put -v first: UHistLib.writeMessage() reads the verbose flag in argv[1].
#
#               As a service: one unit per site, uhopenweather<InstanceID>.service,
#               generated from /etc/uhistorian/services/uhopenweather.service.in.
#
#   Tags:       the same 7 measures are read for every site. A tag is found by its
#               InstrumentTag "<measure>.<SiteID>", e.g. OW_Temp.VALDAVID, so that
#               the sites never share a tag. Missing tags are created when
#               auto_create_tags is true.
#
#   API key:    one key for all the sites, read from the secret file
#               /etc/uhistorian/openweather/api_key (written by the Parameters page).
#               It is no longer read from ConfigMain, and never logged in full.
#
#   Exit codes: 0  instance inactive (Active=0): nothing to do, not restarted
#               2  configuration error: not restarted until it is fixed
#               1  other startup error: restarted by systemd
#
#   Modified by     Date        Comments
#   M. Daigle       20FEB2022   Add the new license validation
#   M. Daigle       30NOV2026   HTTPS, parametrized SQL, single transaction,
#                               DB reconnect, API key masking, clean shutdown
#   Review          DEC2026     Configuration from DataSourceInstance.Config (JSON),
#                               one site per instance (SiteID), InstrumentTag
#                               "<measure>.<SiteID>", API key from a secret file,
#                               missing tags created, interval from the Config;
#                               InstrumentTags not updated (0 row) are reported
#   M.Daigle        17DEC2026   Value = convertSignalToValue(signal, Tags.SignalToValueEq),
#                               Signal keeps the number given by OpenWeather
#   M.Daigle        27DEC2026   PostgreSQL as an alternative (UHIST_DB_ENGINE):
#                               InstrumentTag compared without case
#
##################################################################################
import sys
import math
import json
import signal
import argparse

# change the value for Linux
sys.path.append("/UHist/BIN/Lib")  # Linux
from UHistLib import *
import UHistLib
from Config import *

# time, datetime, schedule and Fore already come from UHistLib (star import);
# imported explicitly so this file does not depend on that side effect
import re
import time
from datetime import datetime
import requests
import schedule
from colorama import Fore

OW_URL = "https://api.openweathermap.org/data/2.5/weather"
HTTP_TIMEOUT = (5, 10)       # (connect, read) in seconds
COLOR_TITLE = '\033[44m'
COLOR_ERROR = '\033[31;1m'

# DataSource.DataSourceID of OpenWeather (DataSource table)
OPENWEATHER_DATASOURCE_ID = 6
CONFIG_SCHEMA = 1
SITE_RE = re.compile(r'^[A-Za-z0-9_-]{1,20}$')

EXIT_INACTIVE = 0
EXIT_ERROR = 1
EXIT_CONFIG = 2

# measure -> (description, unit, digits, zero, span, typical) used to create a missing tag.
# Same measures and order as OW_MEASURES in parameters/interfaces.py.
MEASURES = {
    'OW_Temp':      ('Température actuelle', '°C', 1, -40, 40, 0),
    'OW_TempMin':   ('Température minimum', '°C', 1, -40, 40, 0),
    'OW_TempMax':   ('Température maximum', '°C', 1, -40, 40, 0),
    'OW_Humidity':  ('Humidité actuelle', '%', 0, 0, 100, 50),
    'OW_Pressure':  ('Pression atmosphérique actuelle', 'kPa', 1, 95, 105, 101.3),
    'OW_WindSpeed': ('Vitesse du vent actuelle', 'km/h', 1, 0, 100, 10),
    'OW_WindDir':   ('Direction du vent actuelle', '°', 0, 0, 360, 180),
}

# set to True by the signal handler to leave the main loop
bolStop = False


def onSignal(signum, frame):
    global bolStop
    bolStop = True


class ConfigError(Exception):
    pass


def instrumentTagClause(intCount=1):
    # WHERE clause on InstrumentTag for intCount values: not case sensitive on PostgreSQL,
    # as with SQL Server (parameters are then lowered by the database)
    if strDBEngine == "postgresql":
        return "lower(InstrumentTag) IN (%s)" % ",".join(["lower(?)"] * intCount)
    return "InstrumentTag IN (%s)" % ",".join(["?"] * intCount)


def parseConfig(strJSON):
    # Validates DataSourceInstance.Config and returns a complete dictionary.
    # Same rules as the Django page (parameters/interfaces.py, read_openweather_config).
    try:
        dictConfig = json.loads(strJSON or "")
    except ValueError as e:
        raise ConfigError("Config is not valid JSON: " + str(e))
    if not isinstance(dictConfig, dict):
        raise ConfigError("Config must be a JSON object")
    if dictConfig.get("schema", CONFIG_SCHEMA) != CONFIG_SCHEMA:
        raise ConfigError("unsupported Config schema " + repr(dictConfig.get("schema")))

    strSite = dictConfig.get("site_id")
    if not isinstance(strSite, str) or not SITE_RE.match(strSite.strip()):
        raise ConfigError("site_id must be 1 to 20 letters, digits, - or _")

    def number(strKey, dblMin, dblMax, bolInteger=False, default=None):
        value = dictConfig.get(strKey, default)
        if isinstance(value, bool) or not isinstance(value, (int, float)) or \
                (isinstance(value, float) and not math.isfinite(value)) or \
                (bolInteger and not isinstance(value, int)) or not dblMin <= value <= dblMax:
            raise ConfigError("%s must be a%s number from %s to %s"
                              % (strKey, "n integer" if bolInteger else "", dblMin, dblMax))
        return value

    bolAutoCreate = dictConfig.get("auto_create_tags", True)
    if not isinstance(bolAutoCreate, bool):
        raise ConfigError("auto_create_tags must be true or false")

    return {
        "site_id": strSite.strip(),
        "latitude": number("latitude", -90, 90),
        "longitude": number("longitude", -180, 180),
        "interval_s": number("interval_s", 60, 3600, True, 300),
        "auto_create_tags": bolAutoCreate,
    }


class OpenWeather:

    def __init__(self, intInstanceID):
        self.intInstanceID = intInstanceID
        self.strInstanceName = ""
        self.intDataSourceID = OPENWEATHER_DATASOURCE_ID
        self.config = {}
        self.OpenWeatherAPIKey = None
        self.bolReconnectDB = False
        self.lastDBError = None
        self.lastDBErrorTime = 0
        self.dictTagColumnSize = {}
        self.setMissingReported = set()    # measures without a tag, already reported

    # ------------------------------------------------------------------
    # helpers
    # ------------------------------------------------------------------
    def instrumentTag(self, strMeasure):
        # same rule as instrument_tag() in parameters/interfaces.py
        return strMeasure + "." + self.config["site_id"]

    def appName(self):
        return "SCOpenWeather-" + self.config.get("site_id", str(self.intInstanceID))

    def scrub(self, strText):
        """Remove the API key from any text before it goes to the logs
        (requests exceptions contain the full URL, including appid)."""
        strText = str(strText)
        if self.OpenWeatherAPIKey:
            strText = strText.replace(str(self.OpenWeatherAPIKey), "****")
        return strText

    def logError(self, e):
        strMessage = ("ERROR in program execution (" + self.appName() + ")... - "
                      + self.scrub(e).replace("'", "|"))
        # writeMessage() prints ONLY in verbose mode (-v / -debug as first argument).
        # Errors must reach journald and the log file even without -v, so:
        # bolAlarmX=True, bolLogFile=True, bolShowTime=True, bolByPassDisplay=True
        writeMessage(strMessage, COLOR_ERROR, True, True, True, True, True)
        return strMessage

    def logErrorToDB(self, strMessage):
        # MessageLog table, throttled: the same error is written once per hour
        # (an Internet outage would otherwise add 288 rows per day)
        fltNow = time.time()
        if strMessage != self.lastDBError or fltNow - self.lastDBErrorTime > 3600:
            writeMessToDB(strMessage, 3, self.appName())
            self.lastDBError = strMessage
            self.lastDBErrorTime = fltNow

    # ------------------------------------------------------------------
    # startup
    # ------------------------------------------------------------------
    def loadConfig(self):
        UHistLib.dBase.execute(
            "SELECT InstanceName, Active, Config, DataSourceID FROM DataSourceInstance WHERE InstanceID=?",
            (self.intInstanceID,))
        row = UHistLib.dBase.fetchone()
        UHistLib.cnxn.commit()
        if row is None:
            raise ConfigError("DataSourceInstance %d does not exist" % self.intInstanceID)
        if row.DataSourceID != OPENWEATHER_DATASOURCE_ID:
            raise ConfigError("instance %d belongs to DataSource %d, not to OpenWeather (%d)"
                              % (self.intInstanceID, row.DataSourceID, OPENWEATHER_DATASOURCE_ID))
        if not row.Active:
            writeMessage("Instance %d (%s) is inactive: exit." % (self.intInstanceID, row.InstanceName), Fore.YELLOW)
            sys.exit(EXIT_INACTIVE)

        self.strInstanceName = row.InstanceName
        self.intDataSourceID = row.DataSourceID
        self.config = parseConfig(row.Config)

        try:
            # a trailing space or newline gives a 401
            self.OpenWeatherAPIKey = str(read_secret('openweather', 'api_key')).strip()
        except Exception as e:
            raise ConfigError("no OpenWeather API key: save it on the Parameters page "
                              "(file /etc/uhistorian/openweather/api_key): " + str(e))
        if not self.OpenWeatherAPIKey:
            raise ConfigError("the OpenWeather API key file is empty")

        writeMessage('Instance: %d (%s)' % (self.intInstanceID, self.strInstanceName))
        writeMessage('SiteID: ' + self.config["site_id"])
        writeMessage('Latitude: ' + str(self.config["latitude"]))
        writeMessage('Longitude: ' + str(self.config["longitude"]))
        writeMessage('Interval: ' + str(self.config["interval_s"]) + ' s')
        writeMessage('Auto create tags: ' + ('yes' if self.config["auto_create_tags"] else 'no'))
        # never log the full key
        writeMessage('OpenWeather API Key: ****' + self.OpenWeatherAPIKey[-4:])

    def loadTagColumnSizes(self):
        # CreateTag() never cuts TagName and InstrumentTag: refuse a too long one here
        UHistLib.dBase.execute(
            "SELECT COLUMN_NAME, CHARACTER_MAXIMUM_LENGTH FROM INFORMATION_SCHEMA.COLUMNS "
            "WHERE TABLE_NAME='Tags' AND COLUMN_NAME IN ('TagName','InstrumentTag')")
        for row in UHistLib.dBase.fetchall():
            if row.CHARACTER_MAXIMUM_LENGTH is not None and row.CHARACTER_MAXIMUM_LENGTH > 0:
                self.dictTagColumnSize[row.COLUMN_NAME] = row.CHARACTER_MAXIMUM_LENGTH
        UHistLib.cnxn.commit()

    def ensureTags(self):
        # create the missing tags of the site (auto_create_tags), report the others once
        for strMeasure, (strDesc, strUnit, intDigits, dblZero, dblSpan, dblTypical) in MEASURES.items():
            strInstrumentTag = self.instrumentTag(strMeasure)
            UHistLib.dBase.execute("SELECT TagID FROM Tags WHERE " + instrumentTagClause(), (strInstrumentTag,))
            if UHistLib.dBase.fetchone() is not None:
                continue
            if not self.config["auto_create_tags"]:
                if strMeasure not in self.setMissingReported:
                    self.setMissingReported.add(strMeasure)
                    writeMessage('No tag for InstrumentTag ' + strInstrumentTag + ' (auto creation off)', Fore.YELLOW)
                continue
            strTagName = self.config["site_id"] + ":" + strMeasure + ".pv"
            if len(strTagName) > self.dictTagColumnSize.get('TagName', len(strTagName)) or \
                    len(strInstrumentTag) > self.dictTagColumnSize.get('InstrumentTag', len(strInstrumentTag)):
                writeMessage('Tag not created (name too long): ' + strTagName, Fore.RED)
                continue
            # CreateTag(strTagName,strDescription,strShortDesc,strDataType,strUnits,intDigit,intDataSource,intScan,strInstrumentTag,intZero,intSpan,intTypical)
            CreateTag(strTagName, strDesc + " (" + self.config["site_id"] + ")", "", "FLOAT32", strUnit,
                      intDigits, self.intDataSourceID, 1, strInstrumentTag, dblZero, dblSpan, dblTypical)
            writeMessage('Tag ' + strTagName + ' has been created (InstrumentTag ' + strInstrumentTag + ')')
        UHistLib.cnxn.commit()

    def initInterface(self):
        # NOTE: exceptions are NOT swallowed here. If the init fails, the
        # service must stop (exit code 1 or 2) so systemd can decide.

        # define the current time
        UHistLib.strCurTime = time.strftime('%H:%M:%S', time.localtime())
        UHistLib.strCurDateTime = time.strftime('%d-%b-%Y %H:%M:%S', time.localtime())

        # print start statements
        writeMessage("**** ***** ***** ***** ***** ***** ***** **** **** *****", COLOR_TITLE)
        writeMessage("****                                               *****", COLOR_TITLE)
        writeMessage("****      UHistorian OpenWeather Interface         *****", COLOR_TITLE)
        writeMessage("****      Startup Time: " + UHistLib.strCurDateTime + "       *****", COLOR_TITLE)
        writeMessage("****                                               *****", COLOR_TITLE)
        writeMessage("**** ***** ***** ***** ***** ***** ***** **** **** *****", COLOR_TITLE)
        writeMessage("")

        # open SQL Server database connection
        SetDBConnection()

        # instance settings (site, coordinates, interval) and API key
        self.loadConfig()

        # tags of the site
        self.loadTagColumnSizes()
        self.ensureTags()

    # ------------------------------------------------------------------
    # OpenWeather
    # ------------------------------------------------------------------
    def getWeather(self):
        params = {
            "lat": self.config["latitude"],
            "lon": self.config["longitude"],
            "units": "metric",
            "appid": self.OpenWeatherAPIKey,
        }
        response = requests.get(OW_URL, params=params, timeout=HTTP_TIMEOUT)

        # do not use raise_for_status(): its message contains the URL (and the key)
        if response.status_code != 200:
            raise RuntimeError("OpenWeather HTTP " + str(response.status_code) + ": " + response.text[:200])

        data = response.json()
        main = data['main']
        wind = data.get('wind', {})
        sysInfo = data.get('sys', {})

        owDatetime = datetime.fromtimestamp(data['dt'])   # server local time (check the Ubuntu timezone)

        # 'deg' (and sometimes 'speed') can be absent when the wind is calm
        windSpeed = wind.get('speed')
        windDir = wind.get('deg')

        values = {
            'OW_Temp':      main['temp'],
            'OW_TempMin':   main['temp_min'],
            'OW_TempMax':   main['temp_max'],
            'OW_Pressure':  main['pressure'] / 10,                 # hPa -> kPa
            'OW_Humidity':  main['humidity'],
            'OW_WindSpeed': windSpeed * 3.6 if windSpeed is not None else None,   # m/s -> km/h
            'OW_WindDir':   windDir,
        }
        values = {k: (round(v, 2) if v is not None else None) for k, v in values.items()}

        writeMessage('')
        writeMessage('Site: ' + self.config["site_id"] + ', OW Timestamp: ' + str(owDatetime))
        if 'sunrise' in sysInfo:
            writeMessage('Sunrise: ' + str(datetime.fromtimestamp(sysInfo['sunrise'])))
        if 'sunset' in sysInfo:
            writeMessage('Sunset: ' + str(datetime.fromtimestamp(sysInfo['sunset'])))
        writeMessage('Current Temperature: ' + str(values['OW_Temp']) + ' C')
        writeMessage('Temperature Min: ' + str(values['OW_TempMin']) + ' C')
        writeMessage('Temperature Max: ' + str(values['OW_TempMax']) + ' C')
        writeMessage('Humidity: ' + str(values['OW_Humidity']) + ' %')
        writeMessage('Atm Pressure: ' + str(values['OW_Pressure']) + ' kPa')
        writeMessage('Wind Speed: ' + str(values['OW_WindSpeed']) + ' km/h')
        writeMessage('Wind Direction: ' + str(values['OW_WindDir']) + ' degree')

        return owDatetime, values

    # ------------------------------------------------------------------
    # database
    # ------------------------------------------------------------------
    def writeToDB(self, owDatetime, values):
        if self.bolReconnectDB:
            # close the dead connection first, SetDBConnection() does not do it
            try:
                UHistLib.cnxn.close()
            except Exception:
                pass
            SetDBConnection()
            self.bolReconnectDB = False
            # tags deleted or added while the connection was down
            self.ensureTags()

        # check if the timestamp changed since the last write (tag OW_Temp of this site)
        UHistLib.dBase.execute("SELECT TimeStamp FROM vwTagSnapShot_Tags WHERE " + instrumentTagClause(),
                               self.instrumentTag('OW_Temp'))
        rowTS = UHistLib.dBase.fetchone()
        lastTS = rowTS.TimeStamp if rowTS is not None else None
        writeMessage('>>>>> LAST TIMESTAMP: ' + str(lastTS) + ', NEW TIMESTAMP: ' + str(owDatetime))

        if lastTS == owDatetime:
            # pyodbc autocommit is off: end the transaction opened by the SELECT
            UHistLib.cnxn.commit()
            return

        writeMessage('>>> Data write to DB <<<<', Fore.RED)
        # all tags in ONE transaction: either everything is written or nothing
        lstNotFound = []
        # Tags.SignalToValueEq of the measures, read at every write: a change made on the
        # Parameters page is effective without a restart
        lstTags = [self.instrumentTag(m) for m in values]
        UHistLib.dBase.execute(
            "SELECT InstrumentTag, SignalToValueEq FROM Tags WHERE " + instrumentTagClause(len(lstTags)),
            lstTags)
        dictEquation = {row.InstrumentTag.lower(): row.SignalToValueEq for row in UHistLib.dBase.fetchall()}
        for strMeasure, dblSignal in values.items():
            if dblSignal is None:
                continue
            strInstrumentTag = self.instrumentTag(strMeasure)
            # signal (as given by OpenWeather) -> value stored in the tag; no equation: the
            # same number. A bad equation is logged and the tag is not updated.
            dblValue = convertSignalToValue(dblSignal, dictEquation.get(strInstrumentTag.lower()), strInstrumentTag)
            if dblValue is None:
                continue
            UHistLib.dBase.execute(
                "UPDATE vwTagSnapShot_Tags SET Value=?, Signal=?, TimeStamp=? WHERE " + instrumentTagClause(),
                dblValue, dblSignal, owDatetime, strInstrumentTag)
            # 0 row: no tag with this InstrumentTag visible in vwTagSnapShot_Tags
            if UHistLib.dBase.rowcount == 0:
                lstNotFound.append(strInstrumentTag)
        UHistLib.cnxn.commit()
        if lstNotFound:
            strMessage = self.logError("No row in vwTagSnapShot_Tags for InstrumentTag: " + ", ".join(lstNotFound))
            self.logErrorToDB(strMessage)

    # ------------------------------------------------------------------
    # scheduled job
    # ------------------------------------------------------------------
    def runInterface(self):
        # 1) get the data from OpenWeather
        try:
            owDatetime, values = self.getWeather()
        except Exception as e:
            strMessage = self.logError(e)
            self.logErrorToDB(strMessage)
            return

        # 2) write to the database
        try:
            self.writeToDB(owDatetime, values)
        except Exception as e:
            # DB error: only the log file / journald (the DB itself may be down)
            self.logError(e)
            try:
                UHistLib.cnxn.rollback()
            except Exception:
                pass
            # the connection may be dead (SQL Server restart, idle timeout...):
            # reopen it at the next run
            self.bolReconnectDB = True


def parseArguments():
    parser = argparse.ArgumentParser(description="uHistorian OpenWeather interface")
    parser.add_argument("-v", "--verbose", action="store_true", help="display the messages (put it first)")
    parser.add_argument("-debug", dest="debug", action="store_true", help=argparse.SUPPRESS)
    parser.add_argument("instance", type=int, help="DataSourceInstance.InstanceID")
    args = parser.parse_args()
    if args.instance <= 0:
        parser.error("instance must be a positive InstanceID")
    return args


# ##### MAIN PROCEDURE TO EXECUTE FROM THE CONSOLE ######
def main():
    args = parseArguments()

    signal.signal(signal.SIGTERM, onSignal)   # systemctl stop
    signal.signal(signal.SIGINT, onSignal)    # Ctrl-C

    objOpenW = OpenWeather(args.instance)
    try:
        objOpenW.initInterface()
    except SystemExit:
        raise
    except ConfigError as e:
        objOpenW.logError("Configuration error, instance %d: %s" % (args.instance, e))
        sys.exit(EXIT_CONFIG)     # not restarted by systemd until the Config is fixed
    except Exception as e:
        objOpenW.logError(e)
        sys.exit(EXIT_ERROR)      # non-zero exit code -> systemd (Restart=on-failure) retries

    # first run
    objOpenW.runInterface()

    # create process schedule
    schedule.every(objOpenW.config["interval_s"]).seconds.do(objOpenW.runInterface)

    # main loop
    while not bolStop:
        schedule.run_pending()
        time.sleep(1)

    writeMessage("OpenWeather interface stopped")
    try:
        UHistLib.cnxn.close()
    except Exception:
        pass

if __name__ == "__main__":
    main()
