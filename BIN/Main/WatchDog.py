#################################################################################
#
#   uHistorian Modules and Tags watchdog
#
#   Title:      WatchDog.py
#   By:         P.Brisson
#   Date:       April 7, 2020
#
#   Modified by     Date        Comments
#   M.Daigle        09DEC2026   Module table replaced by Device
#   M.Daigle        27DEC2026   PostgreSQL: rollback after an error, settings read again
#                               at each run, first run after one minute. One message for
#                               all the devices and tags in fault, at most once per
#                               period (WatchDogFrequency), not every minute. A message
#                               which reached nobody is tried again. Tags checked: see
#                               TAG_DATASOURCES
#
##################################################################################
import sys

# load all mandatory librairies
sys.path.append(("/UHist/BIN/Lib"))  # Linux 
#sys.path.append("C:\\UHist\\BIN\\Lib") # Windows
try:
    from UHistLib import *
    import UHistLib
except RuntimeError as error:
    # Configuration error found by Config.py (ConfigError: no password...): exit code
    # 78, which the .service file excludes from restarts (RestartPreventExitStatus, #78)
    if not hasattr(error, "exit_code"):
        raise
    print("Configuration error: " + str(error), file=sys.stderr, flush=True)
    sys.exit(error.exit_code)

# DataSource of the tags checked: 2 Calculation, 3 External, 4 Totalizer, 5 MQTT,
# 6 OpenWeather. Not checked: 1 NotAssigned (tags not in use yet)
TAG_DATASOURCES = (2, 3, 4, 5, 6)

def lastDailyTotal(dtNow):
    # when the monthly and yearly totals should last have been computed by Totalizer.py;
    # 5 minutes are allowed for the computation
    intHour, intMinute = map(int, UHistLib.TOTALIZER_DAILY_TIME.split(':'))
    dtRun = dtNow.replace(hour=intHour, minute=intMinute, second=0, microsecond=0)
    if dtNow < dtRun + timedelta(minutes=5):
        dtRun = dtRun - timedelta(days=1)
    return dtRun

class WatchDog:

    def initService(self):
        # print start statements
        strDateTime=time.strftime('%d-%b-%Y %H:%M:%S', time.localtime())
        writeMessage("**** ***** ***** ***** ***** ***** ***** **** **** *****",'\033[44m')
        writeMessage("****                                               *****",'\033[44m')
        writeMessage("****         UHistorian WatchDog Utility           *****",'\033[44m')
        writeMessage("****         Startup Time: " + strDateTime + "    *****",'\033[44m')
        writeMessage("****                                               *****",'\033[44m')
        writeMessage("**** ***** ***** ***** ***** ***** ***** **** **** *****",'\033[44m')
        writeMessage("")
        writeMessage("")
        
        # define the current time
        UHistLib.strCurTime=time.strftime('%H:%M:%S', time.localtime())
        UHistLib.strCurDateTime=time.strftime('%d-%b-%Y %H:%M:%S', time.localtime())
        
        # local sql string for contacts
        self.strSQL = "SELECT * FROM Contact WHERE SendErrorMail=1"

        # devices without any value yet, already listed on the Messages page
        self.setNeverSeen = set()

        # TagID of a totalizer with values waiting -> point reached at the previous run
        self.dicTotalPending = {}

        # open the database connection
        SetDBConnection()

        # Email params
        SetVariableFromParameters()

        # time of the last message, kept over a restart of the service
        self.dtLastSent = self.readLastSent()

    def readLastSent(self):
        UHistLib.dBase.execute("SELECT MAX(TimeStamp) AS LastSent FROM MessageLog WHERE AppName='WatchDog' AND MessageLog LIKE 'Alert sent%'")
        dtLastSent = UHistLib.dBase.fetchone().LastSent
        UHistLib.cnxn.commit()
        return dtLastSent

    def isAlertDue(self,dtNow):
        # one message per period, whatever the number of devices and tags in fault.
        # 5 s of tolerance: the runs are not exactly one minute apart
        if self.dtLastSent is None or self.dtLastSent > dtNow:
            return True
        return dtNow - self.dtLastSent >= timedelta(minutes=UHistLib.intFrequency) - timedelta(seconds=5)

    def sendAlert(self,dtNow,lstDevFault,strDevList,intDevCount,lstTagFault,strTagList):
        # lstDevFault: (DeviceID, log message); lstTagFault: log messages
        if not lstDevFault and not lstTagFault:
            return
        if not self.isAlertDue(dtNow):
            writeMessage(' >> No message sent: the last one is less than ' + str(UHistLib.intFrequency) + ' minutes old')
            return
        # nobody to alert: the period does not start
        UHistLib.dBase.execute(self.strSQL)
        if not UHistLib.dBase.fetchall():
            writeMessage(' >> No message sent: no contact receives the error messages','\033[31;1m')
            return

        # subject of the e-mail: the one of the WatchDog page
        lstSMS = []
        lstMail = []
        if intDevCount > 0:
            lstSMS.append(getText(1001) + "\n" + strDevList)
            lstMail.append(getText(1002) + str(intDevCount) + getText(1003) + "\n\n" + strDevList)
        if lstTagFault:
            lstSMS.append(getText(1004) + "\n" + strTagList)
            lstMail.append(getText(1002) + str(len(lstTagFault)) + getText(1005) + "\n\n" + strTagList)
        UHistLib.strSMSMess = "\n".join(lstSMS)
        UHistLib.strMess = "\n".join(lstMail)

        # the period starts only once sent: otherwise tried again at the next run
        if sendMailSMS(None,None,self.strSQL,1):
            self.dtLastSent = dtNow
            for intDeviceID, strLog in lstDevFault:
                writeMessToDB(strLog,3,"WatchDog")
                self.updateLastAlert(intDeviceID)
            for strLog in lstTagFault:
                writeMessToDB(strLog,3,"WatchDog")
            # read by readLastSent(): keep the beginning of this text
            writeMessToDB('Alert sent: ' + str(intDevCount) + ' device(s), ' + str(len(lstTagFault)) + ' tag(s)',1,"WatchDog")

    def recoverConnection(self):
        # after an error: a failed transaction must be closed before the next statement
        # (PostgreSQL). Connection lost (database restarted...): exit, systemd restarts us
        try:
            UHistLib.cnxn.rollback()
            UHistLib.dBase.execute("SELECT 1")
            UHistLib.dBase.fetchone()
            UHistLib.cnxn.commit()
        except Exception as e:
            print("Database connection lost: " + str(e), file=sys.stderr, flush=True)
            sys.exit(1)
        
    def isTotalizerLate(self,rowTag,dtNow):
        # A total is not checked by its age, but by what Totalizer.py should have done
        if rowTag.TotalizerType in (2, 3):
            # monthly, yearly: the last daily run
            return rowTag.TimeStamp < lastDailyTotal(dtNow)

        # daily or never reset, computed every 30 s: archived values of the source tag are
        # waiting, and the total has not moved since the previous run, one minute ago. A
        # source without new value is not a fault of the total (it has its own check)
        UHistLib.dBase.execute("SELECT LastTotalTimeStamp FROM TagSnapshot WHERE TagID=?", (rowTag.TagID,))
        dtReached = UHistLib.dBase.fetchone().LastTotalTimeStamp or rowTag.TimeStamp
        UHistLib.dBase.execute("SELECT MAX(TimeStamp) AS LastSource FROM TagData WHERE TagID=? AND TimeStamp<=?",
                               (rowTag.TotalSourceTagID or 0, dtNow.replace(microsecond=0)))
        dtSource = UHistLib.dBase.fetchone().LastSource
        dtPrevious = self.dicTotalPending.pop(rowTag.TagID, None)
        # Totalizer.py works to the second
        if dtSource is None or dtSource < dtReached + timedelta(seconds=1):
            return False
        self.dicTotalPending[rowTag.TagID] = dtReached
        return dtPrevious == dtReached

    def updateLastAlert(self,intDeviceID):
        # update the field last alert sent
        try:
            # built the SQL string
            strSQL = "UPDATE Device SET LastAlert=GETDATE() WHERE DeviceID = " + str(intDeviceID)
            # execute the SQL string
            UHistLib.dBase.execute(strSQL)
            UHistLib.cnxn.commit()
        except:
            writeMessage("Error occured in updateLastAlert.",'\033[31;1m')
            self.recoverConnection()
            
    def updateZoneLastAlert(self,intZoneID):
        # update the field last alert sent
        try:
            # built the SQL string
            strSQL = "UPDATE Zone SET LastAlert=GETDATE() WHERE ZoneID = " + str(intZoneID)
            # execute the SQL string
            UHistLib.dBase.execute(strSQL)
            UHistLib.cnxn.commit()
        except:
            writeMessage("Error occured in updateZoneLastAlert.",'\033[31;1m')            
            self.recoverConnection()
        
    def updateDeviceStatus(self,intDeviceID,strDeviceStatus):
        try:
            # built the SQL string
            # only when it changes: an update also sets the traceability columns
            strSQL = "UPDATE Device SET Status=" + strDeviceStatus + " WHERE DeviceID = " + str(intDeviceID) \
                     + " AND COALESCE(Status,-1)<>" + strDeviceStatus
            # execute the SQL string
            UHistLib.dBase.execute(strSQL)
            UHistLib.cnxn.commit()
        except:
            writeMessage("Error occured in UpdateDeviceStatus.",'\033[31;1m')
            self.recoverConnection()

    def updateTagStatus(self,intTagID,strTagStatus):
        try:
            # built the SQL string
            # only when it changes: an update also sets UpdatedBy and UpdatedDT
            strSQL = "UPDATE Tags SET Status=" + strTagStatus + " WHERE TagID = " + str(intTagID) \
                     + " AND COALESCE(Status,-1)<>" + strTagStatus
            # execute the SQL string
            UHistLib.dBase.execute(strSQL)
            UHistLib.cnxn.commit()
        except:
            writeMessage("Error occured in UpdateTagStatus.",'\033[31;1m')
            self.recoverConnection()

    def runWatchDogTask(self):
        try:
            # get the WatchDog Parameters
            writeMessage("")
            writeMessage(" *** WatchDog EXECUTION ", Back.BLUE + Fore.WHITE, True,True,False,True)
            writeMessage("")
            # the Email and WatchDog pages can change the settings while the service runs
            SetVariableFromParameters()
            dtNow = datetime.now()
            lstDevFault = []    # (DeviceID, log message)
            lstTagFault = []    # log messages
            intDevCount = 0
            strDevList = ""
            strTagList = ""
            
            # check Devices activity
            if UHistLib.bolCheckModule:
                # Get the Devices configuration
                writeMessage("Get the Devices configuration...")
                strSQL = "SELECT * FROM Device WHERE Active=1 ORDER BY DeviceID"
                UHistLib.dBase.execute(strSQL)
                rowsDevice = UHistLib.dBase.fetchall()
                
                # if no device, put the condition to false
                if not rowsDevice:
                    UHistLib.bolCheckModule=False
                    writeMessage(">>> NO DEVICE FOUND...",'\033[31;1m')
                    
                # Loop the Devices and notify if a Device is on or off
                for rowDevice in rowsDevice:
                    # DeviceName and Description are nullable: never let one device stop the service
                    strName = rowDevice.DeviceName or ('#' + str(rowDevice.DeviceID))
                    strDesc = rowDevice.Description or ''
                    writeMessage("")
                    writeMessage('>>> Check DEVICE: ' + strName )
                    # is the tag last timestamp is less than now - time offset
                    dtNowPlusLagTime = datetime.now() - timedelta(minutes=UHistLib.intFrequency)
                    if rowDevice.LastAlive == None or rowDevice.LastAlive < dtNowPlusLagTime:
                        writeMessage('>>> DEVICE ' + strName + ' IN FAULT...', Back.RED + Fore.WHITE)
                        intDevCount = intDevCount + 1
                        if rowDevice.LastAlive != None:
                            strDevList = strDevList + "" + strName + " - " + strDesc + ", LastAlive=" + str(rowDevice.LastAlive) + " \n\n"
                            writeMessage("*** " +  strName + ' - ' + strDesc + ', LastAlive= ' + str(rowDevice.LastAlive) + ', LastAlert= ' + str(rowDevice.LastAlert),'\033[31;1m')
                            lstDevFault.append((rowDevice.DeviceID, 'Device= ' + strName + ' has not been updated (LastAlive= ' + str(rowDevice.LastAlive) + ')'))
                        else:
                            strDevList = strDevList + "" + strName + " - " + strDesc + ", No LastAlive value to be checked" + " \n\n"
                            if rowDevice.DeviceID not in self.setNeverSeen:
                                self.setNeverSeen.add(rowDevice.DeviceID)
                                writeMessToDB('Device= ' + strName + ' - ' + strDesc + ' has not been updated (LastAlive= None )',3,"WatchDog")    
                            writeMessage("*** " +  strName + ' - ' + strDesc + ', LastAlive= None','\033[31;1m')                        


                        self.updateDeviceStatus(rowDevice.DeviceID, '1')
                    else:
                        writeMessage('>>> DEVICE ' + strName + ' OK ...','\033[32;1m')
                        self.updateDeviceStatus(rowDevice.DeviceID, '0')
                    
            if UHistLib.bolCheckTag:
                # Get the tags with Scan ON
                strSQL = "SELECT * FROM vwTagSnapShot_Tags WHERE DataSource IN (" + ",".join(map(str,TAG_DATASOURCES)) + ") AND ScanState=1"
                UHistLib.dBase.execute(strSQL)
                rowsTag = UHistLib.dBase.fetchall()
                
                # # Loop the tags and check their last timestamp 
                for rowTag in rowsTag:
                    try:
                        if rowTag.TimeStamp is None:
                            writeMessage('>>> TAG ' + rowTag.TagName + ' has no value yet')
                            continue
                        if rowTag.DataSource == 4:      # Totalizer
                            bolFault = self.isTotalizerLate(rowTag,dtNow)
                        else:
                            # is the tag last timestamp is less than now - time offset
                            bolFault = rowTag.TimeStamp < datetime.now() - timedelta(minutes=UHistLib.intFrequency)
                        if bolFault:
                            writeMessage('>>> TAG ' + rowTag.TagName + ' IN FAULT...','\033[31;1m')
                            strTagList = strTagList + "" + rowTag.TagName + ", TimeStamp=" + rowTag.TimeStamp.strftime("%b %d %Y %H:%M:%S") + " \n\n"
                            lstTagFault.append('Tag= ' + rowTag.TagName + ' has not been updated (last timestamp= ' + rowTag.TimeStamp.strftime("%b %d %Y %H:%M:%S") + ')')
                            writeMessage("** " +  rowTag.TagName + ', timestamp= ' + rowTag.TimeStamp.strftime("%b %d %Y %H:%M:%S"),'\033[31;1m')
                            self.updateTagStatus(rowTag.TagID, '1')
                        else:
                            self.updateTagStatus(rowTag.TagID, '0')            
                            writeMessage('>>> TAG ' + rowTag.TagName + ' OK ...','\033[32;1m')
                    except:
                        writeMessage('ERROR WITH TAG: ' + rowTag.TagName,'\033[31;1m')
                        self.recoverConnection()
                    
            # one message for everything, at most once per period
            self.sendAlert(dtNow,lstDevFault,strDevList,intDevCount,lstTagFault,strTagList)

            # end the transaction opened by the reads
            UHistLib.cnxn.commit()
                    
        except Exception as e:
            exc_type, exc_value, exc_traceback = sys.exc_info()
            strMessage = 'EXECUTION ERROR IN WatchDog at LINE NO.: ' + str(exc_traceback.tb_lineno) + ',  ERROR:' + str(e) 
            strMessage = strMessage.replace("'","|")
            writeMessage(strMessage, Fore.RED,True,True)
            self.recoverConnection()
            writeMessToDB(strMessage,3,'WatchDog')

# ##### MAIN PROCEDURE TO EXECUTE FROM THE CONSOLE ######  
# uncomments lines for Linux or for testing in Windows

intScheduleTime = 1 # minutes
intLoopTime = 1 # seconds

objWatchDog = WatchDog()
objWatchDog.initService()

# First run after one minute: right after a boot, the devices and tags have not yet had
# the time to send a value.
# TESTING one execution: uncomment the next line
# objWatchDog.runWatchDogTask()

# create process schedule
schedule.every(intScheduleTime).minutes.do(objWatchDog.runWatchDogTask)

# start infinite while loop
bolEndWhile=True
while bolEndWhile:
    schedule.run_pending()
    time.sleep(intLoopTime)

######
