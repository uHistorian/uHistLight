#################################################################################
#
#   uHistorian MQTT Client Interface
#
#   Title:      uhMQTTInterface.py
#   By:         M.Daigle
#   Date:       October 5th, 2024
#   Details:    The Mosquitto MQTT broker must be available on which the sensors
#               send their data.
#
#   Usage:      uhMQTTInterface.py [-v] <InstanceID>
#
#               InstanceID is DataSourceInstance.InstanceID. Everything else (broker,
#               port, user, topics, tag defaults...) is read from the JSON in
#               DataSourceInstance.Config, edited on the Django Parameters page.
#               Put -v first: UHistLib.writeMessage() reads the verbose flag in argv[1].
#
#               As a service: one unit per instance, uhmqtt<InstanceID>.service,
#               e.g. uhmqtt3.service runs "uhMQTTInterface.py -v 3". The units are
#               generated from /etc/uhistorian/services/uhmqtt.service.in.
#
#   Exit codes: 0  instance inactive (Active=0): nothing to do, not restarted
#               2  configuration error: not restarted until it is fixed
#               1  other error: restarted by systemd
#
#   Security:   - The broker password is never in the database nor on the command
#                 line. It is read from the secret file of the MQTT account,
#                 /etc/uhistorian/mqtt/<username> (e.g. .../mqtt/uh_mosquito), written
#                 by the Django page through uhist-iface-service or by uhsecret.sh.
#               - Every SQL statement on network data is parameterized.
#
#   Modified by     Date        Comments
#   M.Daigle        05OCT2024   First prototype
#   Review          DEC2026     Password/TLS, subscribe in on_connect, paho-mqtt 2.x,
#                               parameterized SQL, numeric payload validation
#   M.Daigle        10DEC2026   Device concept: a new topic also creates its device and
#                               its sensor (registerDeviceSensor), and the tag is linked
#                               to the sensor
#   M.Daigle        10DEC2026   SensorID unique for all the devices
#   M.Daigle        10DEC2026   Tag linked to its sensor by Tags.SensorID (int)
#   Review          DEC2026     Configuration from DataSourceInstance.Config (JSON),
#                               one instance per systemd unit, several topic filters,
#                               tag DataSource from the instance, tag defaults
#   M.Daigle        17DEC2026   Value = convertSignalToValue(signal, Tags.SignalToValueEq),
#                               Signal keeps the raw number received
#   M.Daigle        27DEC2026   PostgreSQL as an alternative (UHIST_DB_ENGINE):
#                               device/sensor registration and tag column sizes
#   M.Daigle        27DEC2026   Device name = second section of the topic (first one
#                               if the topic has only two): uhist/<device>/<measure>
#   M.Daigle        27DEC2026   Device.LastAlive updated with every value received;
#                               a re-enabled tag gets its device back without restart
#
##################################################################################

import os
import sys
import math
import json
import signal
import argparse
from datetime import datetime

# load the Paho MQTT client library (paho-mqtt >= 2.0)
from paho.mqtt import client as mqtt_client
# load the uHistorian library
sys.path.append("/UHist/BIN/Lib")  # Linux
from UHistLib import *
import UHistLib

APP_NAME = "MQTT Client"
# DataSource.DataSourceName this program serves
DATASOURCE_NAME = "MQTT"
CONFIG_SCHEMA = 1

# device type given to the devices created by this interface (see the DeviceType table)
MQTT_DEVICE_TYPE = 'MQTT'
# value written in DeviceSensor.UpdatedBy
MQTT_UPDATED_BY = 'uhMQTTInterface'
# size of Device.DeviceName, DeviceSensor.SensorName and of the descriptions
NAME_SIZE = 50
DESCRIPTION_SIZE = 50

EXIT_INACTIVE = 0
EXIT_ERROR = 1
EXIT_CONFIG = 2


class ConfigError(Exception):
    pass


# ============ CONFIGURATION ============

def _int(dictSection, strKey, intDefault, intMin, intMax):
    value = dictSection.get(strKey, intDefault)
    if isinstance(value, bool) or not isinstance(value, int) or not intMin <= value <= intMax:
        raise ConfigError("%s must be an integer from %d to %d" % (strKey, intMin, intMax))
    return value


def _float(dictSection, strKey, dblDefault):
    value = dictSection.get(strKey, dblDefault)
    if isinstance(value, bool) or not isinstance(value, (int, float)) or not math.isfinite(value):
        raise ConfigError("%s must be a number" % strKey)
    return float(value)


def _str(dictSection, strKey, intMax, bolRequired=False):
    value = dictSection.get(strKey) or ""
    if not isinstance(value, str):
        raise ConfigError("%s must be a text" % strKey)
    value = value.strip()
    if bolRequired and value == "":
        raise ConfigError("%s is required" % strKey)
    if len(value) > intMax:
        raise ConfigError("%s is limited to %d characters" % (strKey, intMax))
    return value


def checkTopicFilter(strFilter):
    # MQTT rules: '#' alone and last, '+' alone in its level
    if strFilter == "" or len(strFilter) > 200 or "\x00" in strFilter:
        return False
    lstLevels = strFilter.split("/")
    for i, strLevel in enumerate(lstLevels):
        if "#" in strLevel and (strLevel != "#" or i != len(lstLevels) - 1):
            return False
        if "+" in strLevel and strLevel != "+":
            return False
    return True


def parseConfig(strJSON, intInstanceID):
    # Validates DataSourceInstance.Config and returns a complete dictionary.
    # Same rules as the Django page (parameters/views.py, read_mqtt_config).
    try:
        dictConfig = json.loads(strJSON or "")
    except ValueError as e:
        raise ConfigError("Config is not valid JSON: " + str(e))
    if not isinstance(dictConfig, dict):
        raise ConfigError("Config must be a JSON object")
    if dictConfig.get("schema", CONFIG_SCHEMA) != CONFIG_SCHEMA:
        raise ConfigError("unsupported Config schema " + repr(dictConfig.get("schema")))

    dictBroker = dictConfig.get("broker") or {}
    dictTag = dictConfig.get("tag_defaults") or {}
    if not isinstance(dictBroker, dict) or not isinstance(dictTag, dict):
        raise ConfigError("broker and tag_defaults must be JSON objects")

    lstTopics = dictConfig.get("topics") or []
    if not isinstance(lstTopics, list) or not lstTopics:
        raise ConfigError("topics must be a non-empty list")
    for strTopic in lstTopics:
        if not isinstance(strTopic, str) or not checkTopicFilter(strTopic):
            raise ConfigError("invalid topic filter " + repr(strTopic))

    strClientID = _str(dictConfig, "client_id", 64)
    if strClientID == "":
        # unique on the broker, stable for the instance
        strClientID = "uhist-mqtt-%d" % intInstanceID

    bolAutoCreate = dictConfig.get("auto_create_tags", True)
    if not isinstance(bolAutoCreate, bool):
        raise ConfigError("auto_create_tags must be true or false")

    return {
        "host": _str(dictBroker, "host", 253, bolRequired=True),
        "port": _int(dictBroker, "port", 1883, 1, 65535),
        "username": _str(dictBroker, "username", 64),
        "tls_ca": _str(dictBroker, "tls_ca", 255),
        "keepalive": _int(dictBroker, "keepalive", 60, 10, 3600),
        "client_id": strClientID,
        "topics": lstTopics,
        "auto_create_tags": bolAutoCreate,
        "zero": _float(dictTag, "zero", -30),
        "span": _float(dictTag, "span", 40),
        "typical": _float(dictTag, "typical", 22),
        "digits": _int(dictTag, "digits", 1, 0, 5),
    }


def loadInstance(intInstanceID):
    # Reads the instance row. Returns (DataSourceID, InstanceName, config) or exits.
    UHistLib.dBase.execute(
        "SELECT i.InstanceID, i.InstanceName, i.Active, i.Config, i.DataSourceID, d.DataSourceName "
        "FROM DataSourceInstance i JOIN DataSource d ON d.DataSourceID = i.DataSourceID "
        "WHERE i.InstanceID = ?", (intInstanceID,))
    row = UHistLib.dBase.fetchone()
    if not row:
        raise ConfigError("DataSourceInstance %d does not exist" % intInstanceID)
    if (row.DataSourceName or "").strip().upper() != DATASOURCE_NAME:
        raise ConfigError("instance %d belongs to data source '%s', not %s"
                          % (intInstanceID, row.DataSourceName, DATASOURCE_NAME))
    if not row.Active:
        writeMessage("Instance %d (%s) is inactive: exit." % (intInstanceID, row.InstanceName), Fore.YELLOW)
        sys.exit(EXIT_INACTIVE)
    return row.DataSourceID, row.InstanceName, parseConfig(row.Config, intInstanceID)


def getPassword(strUsername):
    # the secret file is named after the MQTT account: /etc/uhistorian/mqtt/<username>
    try:
        return str(read_secret('mqtt', strUsername)).strip()
    except Exception as e:
        raise ConfigError("no password for MQTT account '%s' (Parameters page, or "
                          "uhsecret.sh mqtt %s): %s" % (strUsername, strUsername, e))


# ============ RUNTIME STATE ============

intInstanceID = 0
intDataSourceID = 0
dictCfg = {}
dictTagColumnSize = {}
setIgnoredTopics = set()     # unknown topics already reported (auto_create_tags false)
# topics that registerDeviceSensor() could not register since the start: one attempt each,
# so that such a topic does not fill the log at every message
setRegisteredTopics = set()
mqttClient = None


def logError(strWhere, e):
    # display an error without ever stopping the interface
    exc_type, exc_value, exc_traceback = sys.exc_info()
    strLine = str(exc_traceback.tb_lineno) if exc_traceback else "?"
    strMessage = ("ERROR in MQTT Client #%d (%s)... - %s, LINE NO.: %s"
                  % (intInstanceID, strWhere, str(e).replace("'", "|"), strLine))
    writeMessage("****************", '\033[31;1m')
    writeMessage(strMessage, '\033[31;1m')
    writeMessage("****************", '\033[31;1m')


def loadTagColumnSizes():
    # CreateTag() never cuts TagName and InstrumentTag: the caller must refuse a too long one
    if strDBEngine == "postgresql":
        # TagName is citext with a CHECK constraint: no size in INFORMATION_SCHEMA
        dictTagColumnSize.update({'TagName': NAME_SIZE, 'InstrumentTag': 100})
        return
    UHistLib.dBase.execute(
        "SELECT COLUMN_NAME, CHARACTER_MAXIMUM_LENGTH FROM INFORMATION_SCHEMA.COLUMNS "
        "WHERE TABLE_NAME='Tags' AND COLUMN_NAME IN ('TagName','InstrumentTag')")
    for row in UHistLib.dBase.fetchall():
        # -1 means MAX (no practical limit)
        if row.CHARACTER_MAXIMUM_LENGTH is not None and row.CHARACTER_MAXIMUM_LENGTH > 0:
            dictTagColumnSize[row.COLUMN_NAME] = row.CHARACTER_MAXIMUM_LENGTH


def parsePayload(payload):
    # the payload must be a plain number ("21.5"); anything else is refused
    try:
        dblValue = float(payload.decode('utf-8').strip())
    except (UnicodeDecodeError, ValueError):
        return None
    if not math.isfinite(dblValue):     # nan, inf
        return None
    return dblValue


def getDeviceID(strDeviceName):
    # device found by its name, or created (sc_getDevice)
    tplParams = (strDeviceName, ("MQTT " + strDeviceName)[:DESCRIPTION_SIZE], MQTT_DEVICE_TYPE)
    if strDBEngine == "postgresql":
        UHistLib.dBase.execute("SELECT sc_getDevice(?, ?, ?) AS DeviceID", tplParams)
    else:
        UHistLib.dBase.execute(
            "SET NOCOUNT ON; DECLARE @id int; "
            "EXEC @id = dbo.sc_getDevice @strDeviceName=?, @strDeviceDesc=?, "
            "@strDeviceType=?, @strIPAddress=NULL; "
            "SELECT @id AS DeviceID", tplParams)
        # skip the results without columns, if any, to reach the SELECT
        while UHistLib.dBase.description is None and UHistLib.dBase.nextset():
            pass
    return UHistLib.dBase.fetchone().DeviceID


def findSensor(strSensorName):
    # names are not case sensitive, as with SQL Server
    if strDBEngine == "postgresql":
        strSQL = "SELECT DeviceID, SensorID FROM DeviceSensor WHERE lower(SensorName)=lower(?)"
    else:
        strSQL = "SELECT DeviceID, SensorID FROM DeviceSensor WHERE SensorName=?"
    UHistLib.dBase.execute(strSQL, (strSensorName,))
    return UHistLib.dBase.fetchone()


def insertSensor(intDeviceID, strSensorName, strDescription):
    # next SensorID (unique for all the devices); the lock prevents two inserts of the same ID
    tplParams = (intDeviceID, strSensorName, strDescription, MQTT_UPDATED_BY)
    if strDBEngine == "postgresql":
        UHistLib.dBase.execute("LOCK TABLE DeviceSensor IN SHARE ROW EXCLUSIVE MODE")
        UHistLib.dBase.execute(
            "INSERT INTO DeviceSensor (DeviceID, SensorID, SensorName, Description, UpdatedBy, UpdatedDT) "
            "SELECT ?, COALESCE(MAX(SensorID), 0) + 1, ?, ?, ?, GETDATE() "
            "FROM DeviceSensor", tplParams)
    else:
        UHistLib.dBase.execute(
            "INSERT INTO DeviceSensor (DeviceID, SensorID, SensorName, Description, UpdatedBy, UpdatedDT) "
            "SELECT ?, ISNULL(MAX(SensorID), 0) + 1, ?, ?, ?, GETDATE() "
            "FROM DeviceSensor WITH (UPDLOCK, HOLDLOCK)", tplParams)


def registerDeviceSensor(strTopic, intTagID):
    # Find or create the device and the sensor of a topic, then link the tag to the sensor.
    #   topic "uhist/station/temperature"
    #     device name: "station" (second section of the topic; the first one when the
    #                  topic has only two sections)
    #     sensor name: "uhist.station.temperature" (the whole topic, "/" replaced by ".")
    # The device is created active but NOT approved (sc_getDevice): a user approves it
    # in the configuration application.
    # A failure is logged and never stops the update of the tag value.
    if strTopic in setRegisteredTopics:
        return
    setRegisteredTopics.add(strTopic)

    lstSections = [s for s in strTopic.split('/') if s]
    if len(lstSections) < 2:
        writeMessage("No device for topic (a device/sensor topic is expected): " + strTopic, Fore.YELLOW)
        return

    strDeviceName = lstSections[1] if len(lstSections) >= 3 else lstSections[0]
    strSensorName = '.'.join(lstSections)
    # names identify the device and the sensor: they are never cut
    if len(strDeviceName) > NAME_SIZE or len(strSensorName) > NAME_SIZE:
        writeMessage("No device for topic (name too long): " + strTopic[:60], Fore.YELLOW)
        return

    try:
        # device: found by its name, or created
        intDeviceID = getDeviceID(strDeviceName)

        # sensor: found by its name (unique for all the devices), or created
        rowSensor = findSensor(strSensorName)
        if rowSensor is None:
            insertSensor(intDeviceID, strSensorName,
                         '/'.join(lstSections[1:])[:DESCRIPTION_SIZE])
            rowSensor = findSensor(strSensorName)
            strAction = "created"
        else:
            strAction = "found"
            if rowSensor.DeviceID != intDeviceID:
                writeMessage("Sensor " + strSensorName + " belongs to device #" + str(rowSensor.DeviceID)
                             + ", not to " + strDeviceName, Fore.YELLOW)

        # link the tag to the sensor by its ID (Tags.SensorName follows: trg_Tags_SensorLink)
        UHistLib.dBase.execute("UPDATE Tags SET SensorID=? WHERE TagID=?", (rowSensor.SensorID, intTagID))
        UHistLib.cnxn.commit()
        # registered: allow it again if the sensor is deleted and the scan re-enabled later
        setRegisteredTopics.discard(strTopic)
        writeMessage("Device " + strDeviceName + " (#" + str(intDeviceID) + "), sensor "
                     + strSensorName + " " + strAction + ", linked to tag #" + str(intTagID))

    except Exception as e:
        try:
            UHistLib.cnxn.rollback()
        except Exception:
            pass
        logError("registerDeviceSensor", e)


def updateMQTTTag(strTopic, dblSignal):
    # update the MQTT tag snapshot: dblSignal is the number received from the broker, the
    # tag Value is computed from it with Tags.SignalToValueEq
    try:
        # search the tag of this topic (parameterized: the topic comes from the network)
        strSQL = ("SELECT t.TagID, t.TagName, t.ScanState, t.SensorID, t.SignalToValueEq, s.DeviceID "
                  "FROM Tags t LEFT JOIN DeviceSensor s ON s.SensorID = t.SensorID "
                  "WHERE t.InstrumentTag=?")
        if strDBEngine == "postgresql":
            # not case sensitive, as with SQL Server
            strSQL = strSQL.replace("t.InstrumentTag=?", "lower(t.InstrumentTag)=lower(?)")
        UHistLib.dBase.execute(strSQL, (strTopic,))
        rowMQTTTag = UHistLib.dBase.fetchone()

        if not rowMQTTTag:
            if not dictCfg["auto_create_tags"]:
                # report each unknown topic once (bounded memory)
                if strTopic not in setIgnoredTopics and len(setIgnoredTopics) < 1000:
                    setIgnoredTopics.add(strTopic)
                    writeMessage("No tag for topic (auto creation off): " + strTopic, Fore.YELLOW)
                return
            # replace the / by : as a primary tag name
            strTagName = strTopic.replace('/', ':') + ".pv"
            # the names that identify the tag are never cut: refuse a too long one
            if len(strTagName) > dictTagColumnSize.get('TagName', len(strTagName)) \
               or len(strTopic) > dictTagColumnSize.get('InstrumentTag', len(strTopic)):
                writeMessage("Topic refused (too long for a tag): " + strTopic[:60] + "...", Fore.RED)
                return
            # CreateTag(strTagName,strDescription,strShortDesc,strDataType,strUnits,intDigit,intDataSource,intScan,strInstrumentTag,intZero,intSpan,intTypical)
            CreateTag(strTagName, "New Tag for topic: " + strTopic, "", "FLOAT32", "",
                      dictCfg["digits"], intDataSourceID, 1, strTopic,
                      dictCfg["zero"], dictCfg["span"], dictCfg["typical"])
            UHistLib.dBase.execute(strSQL, (strTopic,))
            rowMQTTTag = UHistLib.dBase.fetchone()
            writeMessage("Tag " + rowMQTTTag.TagName + " has been created...")

        # device and sensor of the topic: for a new tag, and for a tag created before
        # the device concept (not yet linked to a sensor). No SensorID with the scan off
        # means the sensor was deleted on purpose (trg_DeviceSensor_Delete): keep it so
        if rowMQTTTag.SensorID is None and rowMQTTTag.ScanState == 1:
            registerDeviceSensor(strTopic, rowMQTTTag.TagID)

        # a tag that exists but is not scanned has been disabled on purpose
        if rowMQTTTag.ScanState != 1:
            return

        # signal -> value (ex.: 4-20 mA -> pressure) with the equation of the tag; the
        # equation is read at every message, a change is effective without a restart.
        # No equation: Value = Signal. Bad equation: logged, the tag is not updated.
        dblValue = convertSignalToValue(dblSignal, rowMQTTTag.SignalToValueEq, rowMQTTTag.TagName)
        if dblValue is None:
            return

        # Value = converted value, Signal = raw value received. With the device ID,
        # Device.LastAlive is updated too ("last connection" on the Devices page)
        updateValInTagSnapshotV2(rowMQTTTag.TagID, dblValue, dblSignal, rowMQTTTag.DeviceID or 0)

    except Exception as e:
        try:
            UHistLib.cnxn.rollback()
        except Exception:
            pass
        logError("updateMQTTTag", e)


# ============ MQTT CALLBACKS ============

def on_connect(client, userdata, flags, reason_code, properties):
    if reason_code.is_failure:
        # ex.: "Not authorized" when the user or the password is refused
        writeMessage("Failed to connect to the broker: " + str(reason_code), Fore.RED)
    else:
        writeMessage("Connected to MQTT Broker!", Fore.GREEN)
        # subscribe at every (re)connection: the broker forgets the subscriptions
        client.subscribe([(strTopic, 0) for strTopic in dictCfg["topics"]])


def on_disconnect(client, userdata, disconnect_flags, reason_code, properties):
    writeMessage("Disconnected from the broker (" + str(reason_code) + "), reconnecting...", Fore.YELLOW)


def on_message(client, userdata, msg):
    # an exception here would stop the whole interface: everything is caught
    try:
        # the message "topic" is divided in 3 sections:
        # - device name
        # - sensor name
        # - sensor type (ex.: temperature, humidity, distance, etc.)
        dblValue = parsePayload(msg.payload)
        if dblValue is None:
            writeMessage("Message refused (not a number) on topic: " + msg.topic, Fore.RED)
            return
        writeMessage(f"'{datetime.now()}' Message: `{dblValue}` Topic: `{msg.topic}` ")
        # dblValue is the signal; updateMQTTTag() converts it with Tags.SignalToValueEq
        updateMQTTTag(msg.topic, dblValue)
    except Exception as e:
        logError("on_message", e)


def on_sigterm(signum, frame):
    # systemctl stop: disconnect cleanly, loop_forever() then returns
    writeMessage("Stop requested (signal %d)..." % signum, Fore.YELLOW)
    if mqttClient is not None:
        mqttClient.disconnect()


def connect_mqtt():
    client = mqtt_client.Client(mqtt_client.CallbackAPIVersion.VERSION2, client_id=dictCfg["client_id"])
    if dictCfg["username"]:
        client.username_pw_set(dictCfg["username"], getPassword(dictCfg["username"]))
    if dictCfg["tls_ca"]:
        client.tls_set(ca_certs=dictCfg["tls_ca"])
    client.on_connect = on_connect
    client.on_disconnect = on_disconnect
    client.on_message = on_message
    client.reconnect_delay_set(min_delay=1, max_delay=60)
    return client


# ============ MAIN ============

def parseArguments():
    parser = argparse.ArgumentParser(description="uHistorian MQTT interface")
    parser.add_argument("-v", "--verbose", action="store_true",
                        help="display the messages (put it first)")
    parser.add_argument("-debug", dest="debug", action="store_true", help=argparse.SUPPRESS)
    parser.add_argument("instance", type=int, help="DataSourceInstance.InstanceID")
    args = parser.parse_args()
    if args.instance <= 0:
        parser.error("instance must be a positive InstanceID")
    return args


def run():
    global intInstanceID, intDataSourceID, dictCfg, mqttClient

    args = parseArguments()
    intInstanceID = args.instance

    writeMessage("uHistorian MQTT Interface", Fore.GREEN)
    writeMessage("*************************", Fore.GREEN)

    # open the database connection (waits for SQL Server if it is still starting)
    SetDBConnection()

    try:
        intDataSourceID, strInstanceName, dictCfg = loadInstance(intInstanceID)
    except ConfigError as e:
        writeMessage("Configuration error, instance %d: %s" % (intInstanceID, e), Fore.RED, True, False, True, True, True)
        sys.exit(EXIT_CONFIG)

    writeMessage("Instance: %d (%s), DataSourceID %d" % (intInstanceID, strInstanceName, intDataSourceID), Fore.GREEN)
    writeMessage("MQTT Broker: %s:%d" % (dictCfg["host"], dictCfg["port"]), Fore.GREEN)
    writeMessage("Topics: " + ", ".join(dictCfg["topics"]), Fore.GREEN)
    writeMessage("Client ID: " + dictCfg["client_id"], Fore.GREEN)
    writeMessage("User: " + (dictCfg["username"] or "(anonymous)"), Fore.GREEN)
    writeMessage("TLS: " + (dictCfg["tls_ca"] or "no"), Fore.GREEN)
    writeMessage("Auto create tags: " + ("yes" if dictCfg["auto_create_tags"] else "no"), Fore.GREEN)
    writeMessage("")

    loadTagColumnSizes()

    try:
        mqttClient = connect_mqtt()
    except ConfigError as e:
        writeMessage("Configuration error, instance %d: %s" % (intInstanceID, e), Fore.RED, True, False, True, True, True)
        sys.exit(EXIT_CONFIG)

    signal.signal(signal.SIGTERM, on_sigterm)

    # connect_async + retry_first_connection: survives a broker not yet available
    mqttClient.connect_async(dictCfg["host"], dictCfg["port"], keepalive=dictCfg["keepalive"])
    try:
        mqttClient.loop_forever(retry_first_connection=True)
    except KeyboardInterrupt:
        mqttClient.disconnect()


if __name__ == '__main__':
    try:
        run()
    except SystemExit:
        raise
    except Exception as e:
        logError("run", e)
        sys.exit(EXIT_ERROR)
