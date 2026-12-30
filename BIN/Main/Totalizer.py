#########################################################################################
#
#   UHistorian Tag value totalizing program.
#
#   Title:      Totalizer.py
#   By:         M.Daigle
#   Date:       June 22, 2019
#
#   Modified by     Date        Comments
#   M.Daigle        27DEC2026   PostgreSQL: rollback after an error, transactions closed.
#                               Time unit "Day", intervals longer than a day, one
#                               incomplete totalizer does not stop the others
#
##################################################################################

import sys

# load all mandatory librairies from SimpliCollect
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

global datetimeFormat
datetimeFormat = '%Y-%m-%d %H:%M:%S'

# Tags.TotalTimeUnit -> seconds: 1 second, 2 minute, 3 hour, 4 day
TIMEUNIT_SECONDS = {1: 1, 2: 60, 3: 3600, 4: 86400}

def recoverConnection():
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
        
def instantTotal():
    try:
        strCurDateTime=time.strftime('%Y-%m-%d %H:%M:%S', time.localtime())
        writeMessage('***** ***** ***** ***** ***** ***** ***** ***** ***** ***** ')
        writeMessage('>> ' + strCurDateTime + ' - RUN instantTotal')
        
        # search all daily totalizer tags
        strSQL = "SELECT * FROM vwTagsSnapshot_TOT WHERE DataSource=4 AND (TotalizerType=1 OR TotalizerType=0) AND ScanState=1"
        UHistLib.dBase.execute(strSQL)
        rowsDailyTag = UHistLib.dBase.fetchall()
        
        for rowDailyTag in rowsDailyTag:
            writeMessage('>> TagID: ' + str(rowDailyTag.TagID))
            # "<vide>" of the tag page is saved as 0
            if not rowDailyTag.TotalSourceTagID or rowDailyTag.TotalTimeUnit not in TIMEUNIT_SECONDS:
                writeMessage('>> TagID ' + str(rowDailyTag.TagID) + ': source tag or time unit missing, not totalized','\033[31;1m')
                continue
            # search tag values for the search interval
            strCurDateTime=time.strftime('%Y-%m-%d %H:%M:%S', time.localtime())
            if rowDailyTag.LastTotalTimeStamp == None:
                # zera the counter value 
                strSQL = "UPDATE TagSnapshot SET Value=0,LastTotalTimeStamp='" + strCurDateTime + "' WHERE TagID=" + str(rowDailyTag.TagID)
                writeMessage(strSQL)
                UHistLib.dBase.execute(strSQL)
                UHistLib.cnxn.commit()
                # insert a zero value in the TagData
                strSQL="INSERT INTO TagData (TagID,Value,TimeStamp) VALUES(" + str(rowDailyTag.TagID) + ",0,'" + strCurDateTime + "')"
                writeMessage(strSQL)
                UHistLib.dBase.execute(strSQL)
                UHistLib.cnxn.commit()
                continue
                
            strLastTotalTimeStamp=str(rowDailyTag.LastTotalTimeStamp)
            writeMessage('************ strCurDateTime: ' + strCurDateTime + ', strLastTotalTimeStamp: ' + strLastTotalTimeStamp)
            strSQL = "SELECT Value,FORMAT(TimeStamp,'yyyy-MM-dd HH:mm:ss') AS TimeStamp FROM TagData" \
                     + " WHERE TagID=" + str(rowDailyTag.TotalSourceTagID) \
                     + " AND Timestamp >= '" + strLastTotalTimeStamp + "'" \
                     + " AND Timestamp <='" + strCurDateTime + "'" \
                     + " ORDER BY TimeStamp ASC"
            writeMessage(strSQL)        
            UHistLib.dBase.execute(strSQL)
            rowsDailyTagData = UHistLib.dBase.fetchall()   
            
            # get the last counted value
            strSQL = "SELECT * FROM TagSnapshot WHERE TagID=" + str(rowDailyTag.TagID)
            writeMessage(strSQL)
            UHistLib.dBase.execute(strSQL)
            rowDailyTagValueData = UHistLib.dBase.fetchone() 
            
            # get the current count value
            if rowDailyTagValueData.Value == None:
                cntValue=0
            else:
                cntValue = rowDailyTagValueData.Value
            writeMessage('1st cntValue: ' + str(cntValue))    
            
            # loop tag's data
            intCount = 1
            dblLastValue=0
            dtLastTimeStamp = rowDailyTagValueData.LastTotalTimeStamp
            
            for rowDailyTagData in rowsDailyTagData:
                writeMessage('rowDailyTagData.Value: ' + str(rowDailyTagData.Value))
                
                if intCount > 1:
                    intDiff=datetime.strptime(str(rowDailyTagData.TimeStamp), datetimeFormat)\
                                - datetime.strptime(str(dtLastTimeStamp), datetimeFormat)
                    writeMessage('>> intDiff: ' + str(intDiff))
                    intTimeDiff = intDiff.total_seconds() / TIMEUNIT_SECONDS[rowDailyTag.TotalTimeUnit]
                    # compute the counter
                    cntCurVal=(rowDailyTagData.Value+dblLastValue)/2 * intTimeDiff
                    cntValue = cntValue + cntCurVal
                    writeMessage('>> intTimeDiff: ' + str(intTimeDiff))
                    writeMessage('>> cntCurVal: ' + str(cntCurVal))
                    writeMessage('>> cntValue: ' + str(cntValue))
                
                intCount=intCount+1
                    
                # get the last value
                dblLastValue = rowDailyTagData.Value
                dtLastTimeStamp = rowDailyTagData.TimeStamp
                writeMessage('dblLastValue: ' + str(dblLastValue))
                writeMessage('dtLastTimeStamp: ' + str(dtLastTimeStamp))
                writeMessage('')
                writeMessage('//////////////////////////////////////////////////////////')
                writeMessage('')
                
            # update the tag snapshot
            if intCount > 1:
                writeMessage(str(dtLastTimeStamp))
                strCurDateTime = str(dtLastTimeStamp)
                writeMessage(strCurDateTime)
                # strCurDateTime=format(dtLastTimeStamp,'%Y-%m-%d %H:%M:%S')   
                
                strSQL = "UPDATE TagSnapshot SET Value=" + str(cntValue) + ",LastTotalTimeStamp='" + strCurDateTime + "' ,TimeStamp='" + strCurDateTime + "' WHERE TagID=" + str(rowDailyTag.TagID)
                writeMessage(strSQL)
                UHistLib.dBase.execute(strSQL)
                UHistLib.cnxn.commit()

        # end the transaction opened by the reads
        UHistLib.cnxn.commit()

    except Exception as e:
        exc_type, exc_value, exc_traceback = sys.exc_info()
        strMessage = 'EXECUTION ERROR (SCTotalizer):' + str(e) + ' LINE NO.: ' + str(exc_traceback.tb_lineno)
        strMessage = strMessage.replace("'","|")
        writeMessage(strMessage,'\033[31;1m')
        #writeMessToDB(strMessage,3,"Totalizer")
        recoverConnection()
        return
    
def dailyTotal():
    try:
        strCurDateTime=time.strftime('%d-%b-%Y %H:%M:%S', time.localtime())
        writeMessage('>> ' + strCurDateTime + ' - RUN dailyTotal')
        
        # search the monthly totalizers tag
        strSQL = "SELECT * FROM vwTagsSnapshot_TOT WHERE DataSource=4 AND TotalizerType=2"
        UHistLib.dBase.execute(strSQL)
        rowsMonthlyTag = UHistLib.dBase.fetchall()
        
        # loop the monthly totalizers and add their source tags
        for rowMonthlyTag in rowsMonthlyTag:
            strSQL = "SELECT * FROM TagSnapshot WHERE TagID=" + str(rowMonthlyTag.TotalSourceTagID)
            UHistLib.dBase.execute(strSQL)
            rowMonthlySourceTag = UHistLib.dBase.fetchone()
            if rowMonthlySourceTag is None:     # no source tag, or deleted
                continue
            
            # update the counting value
            if rowMonthlySourceTag.Value==None:
                dblMthSrcTag=0
            else:
                dblMthSrcTag=rowMonthlySourceTag.Value
                
            if rowMonthlyTag.Value==None:
                dblMthTag=0
            else:
                dblMthTag=rowMonthlyTag.Value
                
            strCurDateTime=time.strftime('%d-%b-%Y %H:%M:%S', time.localtime())            
            strSQL = "UPDATE TagSnapshot SET Value=" + str(dblMthTag + dblMthSrcTag) + " ,TimeStamp='" + strCurDateTime + "' WHERE TagID=" + str(rowMonthlyTag.TagID)
            #print(strSQL)
            UHistLib.dBase.execute(strSQL)
            UHistLib.cnxn.commit()        

        # search the yearly totalizers tag
        strSQL = "SELECT * FROM vwTagsSnapshot_TOT WHERE DataSource=4 AND TotalizerType=3"
        UHistLib.dBase.execute(strSQL)
        rowsYearlyTag = UHistLib.dBase.fetchall()
        # loop the monthly totalizers and add their source tags
        for rowYearlyTag in rowsYearlyTag:
            strSQL = "SELECT * FROM TagSnapshot WHERE TagID=" + str(rowYearlyTag.TotalSourceTagID)
            UHistLib.dBase.execute(strSQL)
            rowYearlySourceTag = UHistLib.dBase.fetchone()
            if rowYearlySourceTag is None:      # no source tag, or deleted
                continue
            # update the counting value
            if rowYearlySourceTag.Value==None:
                dblYrSrcTag=0
            else:
                dblYrSrcTag=rowYearlySourceTag.Value
            if rowYearlyTag.Value==None:
                dblYrTag=0
            else:
                dblYrTag=rowYearlyTag.Value    
            strCurDateTime=time.strftime('%d-%b-%Y %H:%M:%S', time.localtime())             
            strSQL = "UPDATE TagSnapshot SET Value=" + str(dblYrTag + dblYrSrcTag) + " ,TimeStamp='" + strCurDateTime + "' WHERE TagID=" + str(rowYearlyTag.TagID)
            UHistLib.dBase.execute(strSQL)
            UHistLib.cnxn.commit()        
            
        UHistLib.cnxn.commit()
            
    except Exception as e:
        exc_type, exc_value, exc_traceback = sys.exc_info()
        strMessage = 'EXECUTION ERROR (SCTotalizer):' + str(e) + ' LINE NO.: ' + str(exc_traceback.tb_lineno)
        strMessage = strMessage.replace("'","|")
        writeMessage(strMessage,'\033[31;1m')
        recoverConnection()
        writeMessToDB(strMessage,3,"Totalizer")
        return
                        
def dailyTotalReset():
    try:
        strCurDateTime=time.strftime('%d-%b-%Y %H:%M:%S', time.localtime())
        writeMessage('>> ' + strCurDateTime + ' - RUN dailyTotalReset')
        
        # put NULL in LastTotalTimeStamp in order to reset the Value to zero on the next execution of instantTotal()
        strSQL = "UPDATE vwTagsSnapshot_TOT SET LastTotalTimeStamp=NULL WHERE DataSource=4 AND TotalizerType=1"
        UHistLib.dBase.execute(strSQL)
        UHistLib.cnxn.commit()    
    except Exception as e:
        exc_type, exc_value, exc_traceback = sys.exc_info()
        strMessage = 'EXECUTION ERROR (SCTotalizer):' + str(e) + ' LINE NO.: ' + str(exc_traceback.tb_lineno)
        strMessage = strMessage.replace("'","|")
        writeMessage(strMessage,'\033[31;1m')
        recoverConnection()
        writeMessToDB(strMessage,3,"Totalizer")
        return
        
def monthlyTotalReset():
    try:
        strCurDateTime=time.strftime('%d-%b-%Y %H:%M:%S', time.localtime())
        writeMessage('>> ' + strCurDateTime + ' - RUN monthlyTotalReset')
        dt = datetime.today()
        if dt.day == 1:
            # run on the first day of the month to reset the monthly total counts
            strCurDateTime=time.strftime('%d-%b-%Y %H:%M:%S', time.localtime())
            strSQL = "UPDATE vwTagsSnapshot_TOT SET Value=0,TimeStamp='" + strCurDateTime + "' WHERE DataSource=4 AND TotalizerType=2"
            UHistLib.dBase.execute(strSQL)
            UHistLib.cnxn.commit()    
    except Exception as e:
        exc_type, exc_value, exc_traceback = sys.exc_info()
        strMessage = 'EXECUTION ERROR (SCTotalizer):' + str(e) + ' LINE NO.: ' + str(exc_traceback.tb_lineno)
        strMessage = strMessage.replace("'","|")
        writeMessage(strMessage,'\033[31;1m')
        recoverConnection()
        writeMessToDB(strMessage,3,"Totalizer")
        return

def yearlyTotalReset():
    try:
        strCurDateTime=time.strftime('%d-%b-%Y %H:%M:%S', time.localtime())
        writeMessage('>> ' + strCurDateTime + ' - RUN yearlyTotalReset')
        dt = datetime.today()
        if dt.day == 1 and dt.month==1:
            # run on the first day of the year to reset the yearly total counts
            strCurDateTime=time.strftime('%d-%b-%Y %H:%M:%S', time.localtime())
            strSQL = "UPDATE vwTagsSnapshot_TOT SET Value=0,TimeStamp='" + strCurDateTime + "' WHERE DataSource=4 AND TotalizerType=3"
            UHistLib.dBase.execute(strSQL)
            UHistLib.cnxn.commit()    
    except Exception as e:
        exc_type, exc_value, exc_traceback = sys.exc_info()
        strMessage = 'EXECUTION ERROR (SCTotalizer):' + str(e) + ' LINE NO.: ' + str(exc_traceback.tb_lineno)
        strMessage = strMessage.replace("'","|")
        writeMessage(strMessage,'\033[31;1m')
        recoverConnection()
        writeMessToDB(strMessage,3,"Totalizer")
        return

class Totalizer:

    def initVariables(self):

        # define the current time
        UHistLib.strCurTime=time.strftime('%H:%M:%S', time.localtime())
        UHistLib.strCurDateTime=time.strftime('%d-%b-%Y %H:%M:%S', time.localtime())

        # open SQL Server database connection
        SetDBConnection()

    def writeHeader(self):
        # print start statements
        writeMessage("")
        writeMessage("")
        writeMessage("*********************************************************************",'\033[44m')
        writeMessage("     UHistorian Totalizer Engine                                     ",'\033[44m')
        writeMessage("     Startup Time: " + UHistLib.strCurDateTime + "                              ",'\033[44m')
        writeMessage("*********************************************************************",'\033[44m')
        writeMessage("")
        writeMessage("")

        # write a startup message to the log
        writeMessToDB("SC-Totalizer started successfully.",1,"Totalizer")

    def defineSchedule(self):
        # define the schedules
        schedule.every(30).seconds.do(instantTotal)
        schedule.every().day.at(TOTALIZER_DAILY_TIME).do(dailyTotal)
        schedule.every().day.at("00:00").do(dailyTotalReset)
        schedule.every().day.at("00:00").do(monthlyTotalReset)
        schedule.every().day.at("00:00").do(yearlyTotalReset)                    

# ##### MAIN PROCEDURE TO EXECUTE FROM THE CONSOLE ######  
# uncomments lines for Linux or for testing in Windows

intLoopTime = 0.5 # seconds

objTotal = Totalizer()
objTotal.initVariables()
objTotal.writeHeader()
objTotal.defineSchedule()

# start infinite while loop
while True:
    schedule.run_pending()                
    # time.sleep(60)
    time.sleep(1)

# ######
