#################################################################################
#
#      uHistorian Notification Engine
#
#      Title:      Notif.py
#      By:         M.Daigle
#      Date:       January 2nd, 2016
#
#      Modified by      Date        Comments
#      M.Daigle         28APR2024   Bug correction on the back to normal event
#      M.Daigle         25OCT2024   Bug correction on the OnRaiseExec() and OnEndExec() events
#      M.Daigle         27DEC2026   PostgreSQL: NextCheck reset with a date, rollback after
#                                   an error. A failed message keeps its event and is sent
#                                   again; Email settings read again when they change
#
##################################################################################

import sys
import threading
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

from NotifLib import *
        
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

def updateNotifNextCheck(strNextCheck,strNotifID):
    # built the SQL string
    strSQL = "UPDATE Notification SET NextCheck='" + strNextCheck + "' WHERE NotificationID=" + strNotifID 
    # execute the SQL string
    UHistLib.dBase.execute(strSQL)
    UHistLib.cnxn.commit()
        
def updateNotifSent(intDir,rowDB):
    # built the SQL string
    strSQL = "UPDATE Notification SET SentOnce=" + str(intDir) + " WHERE NotificationID=" + str(rowDB.NotificationID)
    # execute the SQL string
    UHistLib.dBase.execute(strSQL)
    UHistLib.cnxn.commit()
    
def updateNotifStatus(intDir,rowDB):
    # built the SQL string
    strSQL = "UPDATE Notification SET Status=" + str(intDir) + " WHERE NotificationID=" + str(rowDB.NotificationID)
    # execute the SQL string
    UHistLib.dBase.execute(strSQL)
    UHistLib.cnxn.commit()    

class Notif:

    dtConfigEmail = None    # ConfigEmail.UpdatedDT of the settings in use

    def reloadEmailSettings(self):
        # the Email page can change the settings while the service runs
        UHistLib.dBase.execute("SELECT UpdatedDT FROM ConfigEmail")
        rowConfig = UHistLib.dBase.fetchone()
        dtUpdated = rowConfig.UpdatedDT if rowConfig else None
        if dtUpdated != self.dtConfigEmail:
            SetVariableFromParameters()
            self.dtConfigEmail = dtUpdated

    def initVariables(self):
        # define the current time
        UHistLib.strCurTime=time.strftime('%H:%M:%S', time.localtime())
        UHistLib.strCurDateTime=time.strftime('%d-%b-%Y %H:%M:%S', time.localtime())

        # open SQL Server database connection
        SetDBConnection()

        # Email params
        self.reloadEmailSettings()

        # reset the Next Check field to zero for all records
        # 1900-01-01 (the 0 of SQL Server): check at once
        strSQL = "UPDATE Notification SET NextCheck='19000101', SentOnce=0" 
        # execute the SQL string
        UHistLib.dBase.execute(strSQL)
        UHistLib.cnxn.commit()

    def writeHeader(self):
        # print start statements
        writeMessage("**** ***** ***** ***** ***** ***** ***** **** **** *****",'\033[44m')
        writeMessage("****                                               *****",'\033[44m')
        writeMessage("****         uHistorian Notification               *****",'\033[44m')
        writeMessage("****         Startup Time: " + UHistLib.strCurDateTime + "    *****",'\033[44m')
        writeMessage("****                                               *****",'\033[44m')
        writeMessage("**** ***** ***** ***** ***** ***** ***** **** **** *****",'\033[44m')
        writeMessage("")
        writeMessage("")

    def runNotifTask(self):
        # initialize all variables
        intLagTime = datetime.now() - datetime.now()

        try:
            self.reloadEmailSettings()

            # get the active notifications to validate
            strSQL = "SELECT * FROM Notification WHERE Active=1 ORDER BY Priority ASC"
            UHistLib.dBase.execute(strSQL)
            rowNotifs = UHistLib.dBase.fetchall()

            for rowNotif in rowNotifs:
                dtNowPlusLagTime = datetime.now()
                intFrequency = UHistLib.convToSeconds(rowNotif.Frequency,rowNotif.FrequencyUnit)  
                dtNextCheck = format(datetime.now() + timedelta(seconds=intFrequency),"%d-%b-%Y %H:%M:%S")
                
                strCurDateTime=time.strftime('%d-%b-%Y %H:%M:%S', time.localtime())
                strMessage='>> ' + strCurDateTime + ' Notif#' +  str(rowNotif.NotificationID) + ' (Active:' + str(rowNotif.Active).upper() + ', NextCheck:' + str(rowNotif.NextCheck) + ', SentOnce:' + str(rowNotif.SentOnce) + ', Resend:' + str(rowNotif.Resend) + ') ------'
                writeMessage(strMessage)
                
                # notification contact SQL
                strSQLContact = "SELECT * FROM NotificationContact INNER JOIN Contact ON NotificationContact.ContactID=Contact.ContactID WHERE NotificationID=" + str(rowNotif.NotificationID)
                writeMessage('******** NEXT CHECK: ' + str(rowNotif.NextCheck ) + ' AND STATUS: ' + str(rowNotif.Status), Fore.WHITE + Back.RED)
                writeMessage('')
                
                if rowNotif.NextCheck == 0 or rowNotif.NextCheck <= datetime.now():
                    writeMessage('   -- Reset NextCheck...',Fore.YELLOW)                
                    updateNotifNextCheck(dtNextCheck,str(rowNotif.NotificationID))
                    # get this Notification conditions
                    strSQL = "SELECT * FROM NotificationCondition WHERE NotificationID=" + str(rowNotif.NotificationID)
                    UHistLib.dBase.execute(strSQL)
                    rowConditions = UHistLib.dBase.fetchall()
                    strCondition = ""
                    strCondMess = ""
                    
                    try:
                        for rowCondition in rowConditions:
                            if rowCondition.ChainOperator == None:
                                strChainOperator = ""
                            else:
                                strChainOperator = rowCondition.ChainOperator
                            # assemble the testing condition
                            if GetTagValByID(rowCondition.TagID) != None:
                                strCondition = strCondition + " " + GetTagValByID(rowCondition.TagID) + rowCondition.ConditionOperator + str(rowCondition.ConditionValue) + " " + strChainOperator.lower()
                                # string for the email...
                                strCondMess = strCondMess + ' ' + getTagName(rowCondition.TagID) + ' = ' + GetTagUnit(rowCondition) + ' ' + rowCondition.ConditionOperator + ' ' + str(rowCondition.ConditionValue) + '\r\n' 

                        # if the combination is true, email it !
                        strMessage='   --' + strCondition + ' = ' + str(eval(strCondition))
                        writeMessage(strMessage,Fore.YELLOW)
                        # evaluation the conditions... If true, set the notification flag (SentOnce) and send the email
                        if eval(strCondition):   
                            # print('')
                            # print('---> NOTIF STATUS: ' + str(rowNotif.Status))
                            # print('')
                            # the notification status is to be delayed NO NOTIFICATION
                            if rowNotif.Status==0 and rowNotif.Delay !=0:
                                writeMessage('***********  DELAY APPLIED FOR NOTIF: ' + str(rowNotif.NotificationID), Fore.RED)
                                print('')
                                dtNextCheck = format(datetime.now() + timedelta(seconds=rowNotif.Delay),"%d-%b-%Y %H:%M:%S")
                                updateNotifNextCheck(dtNextCheck,str(rowNotif.NotificationID))
                                updateNotifStatus(2,rowNotif)
                                
                            # the notification has been delayed NEW NOTIFICATION
                            elif rowNotif.Status==2:
                                # writeMessage('****************** DELAYED NOTIF TRAPPED !!!!!!!!!!!!!!!!', Fore.RED)
                                writeEventHistory(rowNotif.NotificationID,1,strCondMess,0,rowNotif.EventCode,rowNotif.OtherID)
                                updateNotifStatus(1,rowNotif)
                                bolSent = sendMailSMS(rowNotif,strCondMess,strSQLContact,2)
                                # writeMessToDB('NotificationID: ' + str(rowNotif.NotificationID) + ' RAISED: ' + strCondMess,1,"Notification")
                                updateNotifSent(1 if bolSent else 0,rowNotif)
                                # execute the initial program, if any...
                                try:
                                    if rowNotif.OnRaiseExec != None and rowNotif.OnRaiseExec != "":
                                        eval(rowNotif.OnRaiseExec)
                                except:
                                    writeMessage('   -- Error in executing the OnRaiseExec function.',Fore.RED) 
                                
                            # the notification is not delayed, go! NEW NOTIFICATION
                            elif rowNotif.Status==0 and rowNotif.Delay ==0:
                                updateNotifStatus(1,rowNotif)
                                writeEventHistory(rowNotif.NotificationID,1,strCondMess,0,rowNotif.EventCode,rowNotif.OtherID)
                                bolSent = sendMailSMS(rowNotif,strCondMess,strSQLContact,2)
                                # writeMessToDB('NotificationID: ' + str(rowNotif.NotificationID) + ' RAISED: ' + strCondMess,1,"Notification")
                                updateNotifSent(1 if bolSent else 0,rowNotif)
                                # execute the initial program, if any...
                                try:
                                    if rowNotif.OnRaiseExec != None and rowNotif.OnRaiseExec != "":
                                        eval(rowNotif.OnRaiseExec)
                                except:
                                    writeMessage('   -- Error in executing the OnRaiseExec function.',Fore.RED) 
                            
                            # the notification is to be resend, RESEND NOTIFICATION
                            elif rowNotif.Status==1 and (rowNotif.SentOnce==0 or rowNotif.Resend==1):
                                bolSent = sendMailSMS(rowNotif,strCondMess,strSQLContact,2)
                                writeEventHistory(rowNotif.NotificationID,1,strCondMess,1,rowNotif.EventCode,rowNotif.OtherID)
                                # writeMessToDB('NotificationID: ' + str(rowNotif.NotificationID) + ' RAISED: ' + strCondMess,1,"Notification")
                                updateNotifSent(1 if bolSent else 0,rowNotif)
                                
                        # if conditions are back to normal, set the notification flag to False
                        else:
                            if rowNotif.Status==1:   # END OF NOTIFICATION
                                strCondMess = 'Notification # ' + str(rowNotif.NotificationID) + ' back to NORMAL'
                                writeMessage('   -- ' + strMessage,Fore.YELLOW)
                                writeEventHistory(rowNotif.NotificationID,2,strCondMess,2,rowNotif.EventCode,rowNotif.OtherID)                                
                                # writeMessToDB('The Notification # ' + str(rowNotif.NotificationID) + ' changed to NORMAL',1,"Notification")
                                sendMailSMS(rowNotif,strCondMess,strSQLContact,2)
                                # execute the ending program, if any...     
                                try:
                                    if rowNotif.OnEndExec != None and rowNotif.OnEndExec != "":
                                        eval(rowNotif.OnEndExec)          
                                except:
                                    writeMessage('   -- Error in executing the OnEndExec function.',Fore.RED) 

                            else:
                                writeMessage('   -- No message sent',Fore.YELLOW)
                                
                            # reset the notification status
                            updateNotifSent(0,rowNotif)
                            updateNotifStatus(0,rowNotif)
                            writeMessage('   -- Notification Status set to 0',Fore.YELLOW)
                            writeMessage('',Fore.YELLOW)

                    except Exception as e:
                        exc_type, exc_value, exc_traceback = sys.exc_info()             
                        strMessage = 'ERROR WITH NOTIFICATION: ' + rowNotif.NotificationName + ', Condition tested: [' + strCondition + '], Complete error meassage: ' + str(e).replace("'","|")  + ", LINE NO.: " + str(exc_traceback.tb_lineno).replace("'","|")
                        print(strMessage)
                        recoverConnection()
                        writeMessToDB(strMessage,3,'Notification')
                        writeMessage(strMessage,Fore.RED)                        

            # no transaction left open between two cycles
            UHistLib.cnxn.commit()

        except Exception as e:
            exc_type, exc_value, exc_traceback = sys.exc_info()             
            strMessage = "ERROR in Notif.py:  " + str(e).replace("'","|") + ", LINE NO.: " + str(exc_traceback.tb_lineno).replace("'","|")                
            strCurDateTime=time.strftime('%d-%b-%Y %H:%M:%S', time.localtime())
            print(strMessage)
            recoverConnection()
            writeMessToDB(strMessage,3,'Notification')
            writeMessage(strMessage,Fore.RED)

# ##### MAIN PROCEDURE TO EXECUTE FROM THE CONSOLE ######  
# uncomments lines for Linux or for testing in Windows

intLoopTime = 0.1 # seconds

objNotif = Notif()
objNotif.initVariables()
objNotif.writeHeader()

#### TESTING one execution on Windows ONLY
#### Uncomment this block to test for one shot and comment the infinite loop 
objNotif.runNotifTask()
####

##### infinite loop block

# create process schedule
schedule.every(intNotifRate).seconds.do(objNotif.runNotifTask)

# start infinite while loop
while True:
    schedule.run_pending()
    time.sleep(intLoopTime)

######
