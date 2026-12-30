#################################################################################
#
#   uHistorian (c) 2020-2026 - PolyForm Shield License 1.0.0, see LICENSE (27DEC2026)
#   uHistorian Programs Library
#
#   Title:      UHistLib.py
#   By:         M. Daigle
#   Date:       Dec 7, 2021
#
#   Modified by     Date        Comments
#   M.Daigle        10OCT2024   Add cellular SMS commands for notifications
#   M.Daigle        30OCT2024   Try/Except in writeEventHistory()
#   R.Ouellet       NOV2026     openSMTP(): STARTTLS on port 587, clear error for
#                               an unsupported port; SMTP password never displayed
#   R.Ouellet       NOV2026     CreateTag(): Tags.[DataSource] (#98), parameterized
#                               query (no SQL injection from a topic, #71)
#   R.Ouellet       NOV2026     Pushover push notifications: contact with
#                               SMSProvider 'a_Pushover' (#101); Pushover priority
#                               from Notification.Priority
#   R.Ouellet       DEC2026     CreateTag(): description, short description and unit
#                               cut to the size of their column (LEFT, #107)
#   R.Ouellet       DEC2026     SetDBConnection(): waits for SQL Server if it is still
#                               starting, wait_for_database() of Config.py (#125)
#   M.Daigle        DEC2026     Telegram notifications: contact with SMSProvider
#                               'a_Telegram', sendTelegram()
#   M.Daigle        21DEC2026   convertSignalToValue() restored (SignalEq.evaluate,
#                               used by the MQTT and OpenWeather interfaces)
#   M.Daigle        27DEC2026   CreateTag() and writeEventHistory(): SQL valid with SQL
#                               Server and PostgreSQL (no brackets, MAX(EventID))
#   M.Daigle        27DEC2026   TOTALIZER_DAILY_TIME, shared by Totalizer and WatchDog
#   M.Daigle        27DEC2026   sendMailSMS(): a failed message is logged and never
#                               stops the other recipients or the caller; SMTP timeout
#   
##################################################################################

import os,sys
import time
import shutil
import pyodbc
import schedule
import threading
import random
import subprocess
import json
import re
import urllib.error
import urllib.parse
import urllib.request

from math import*

from progress.bar import IncrementalBar, Bar

from datetime import datetime
from datetime import timedelta
from colorama import init, Fore, Back, Style
init(autoreset=True)

# Import smtplib to provide email functions
import smtplib
# Import the email modules
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart

# include parameters Python files
from Config import * 
from TextLib import *
# Signal -> Value equation (Tags.SignalToValueEq), shared with the Django Tags page
import SignalEq

# time of day of the monthly and yearly totals: run by Totalizer.py, checked by WatchDog.py
TOTALIZER_DAILY_TIME = '23:58'

def SetDBConnection():      
    global dBase
    global cnxn 
    
    # open SQL Server database connection, waiting for SQL Server if it is still
    # starting (#125)
    cnxn = wait_for_database()
    dBase = cnxn.cursor()
    writeMessage("DB Connection successful...")

def writeMessage(strMess,strStyle="",bolDisplay=True,bolAlarmX=False,bolLogFile=False,bolShowTime=False,bolByPassDisplay=False):    
    # set the current time
    if bolShowTime:
        strCurDateTime=time.strftime('%d-%b %H:%M', time.localtime())
    else:
        strCurDateTime=""

    # set the message format    
    if bolAlarmX:
        strMessString =  ">>" + strCurDateTime + " " + nz(strMess,"")
    else:
        strMessString =  "" + strCurDateTime + " " + nz(strMess,"")

    # record the message into the log file
    if bolLogFile:
        try:
            # open the log file
            strLog = strLogDir + "UHistLib_" + datetime.now().strftime("%Y-%m-%d") + ".log"
            objLogFile = open(strLog,'a')
            # write the message    
            objLogFile.write(strMessString + " \n")
            objLogFile.close()
        except:
            pass

    # display the message on the console
    # get the application arguments for the verbose mode
    if len(sys.argv)>1:
        strArg = sys.argv[1].lower()
    else:    
        strArg=''
    
    # if verbose mode, print the message
    if strArg.find('-v') == 0 or strArg.find('-debug') == 0 or bolByPassDisplay:
        if bolDisplay:
            if strStyle=="":
                strStyle="\033[0m"           
            
            print(strStyle + strMessString) 

def writeMessToDB(strMess, intMessCode,strAppName):
    try:
        dBase.execute(
            "INSERT INTO MessageLog (AppName,TimeStamp,MessageLog,MessageCode) VALUES (?,GETDATE(),?,?)",
            (strAppName, strMess, intMessCode)
        )
        cnxn.commit()
    except:
        writeMessage('  >> writeMessToDB() - Error writing to Database.', Fore.RED,True,True,True,True)
        
def updateAppLive(intAppNumber):
    try:
        # built the SQL string
        strSQL = "UPDATE ApplicationLive SET LastAlive=GETDATE() WHERE AppID=" + str(intAppNumber)
        # execute the SQL string
        dBase.execute(strSQL)
        cnxn.commit()
    except:
        writeMessage("Cannot update LastAlive in ApplicationLive for AppID: " + str(intAppNumber) ,'\033[31;1m')
        pass  
        
def openSMTP():
    # open the SMTP connection described by ConfigEmail and log in
    #   465: SSL/TLS from the start
    #   587: plain connection upgraded with STARTTLS (required before the login)
    #   25:  plain connection
    try:
        intPort = int(strSMTPPort)
    except (TypeError, ValueError):
        intPort = None

    # timeout: a server that does not answer must not block the service for ever
    if intPort == 465:
        s = smtplib.SMTP_SSL(strSMTPServer,intPort,timeout=30)
        s.ehlo()
    elif intPort == 587:
        s = smtplib.SMTP(strSMTPServer,intPort,timeout=30)
        s.ehlo()
        s.starttls()
        s.ehlo()
    elif intPort == 25:
        s = smtplib.SMTP(strSMTPServer,intPort,timeout=30)
    else:
        raise ValueError("SMTP port " + repr(strSMTPPort) + " is not supported: set SMTPPort to 465, 587 or 25 in ConfigEmail")

    if strSMTPUser is not None and strSMTPUser != "":
        s.login(strSMTPUser,strSMTPPass)
    return s

# Pushover push notifications (#101)
#   Contact: SMSProvider = 'a_Pushover', ContactSMS = the Pushover user key.
#   Application token: secret file UHIST_SECRETS_DIR/pushover/app_token
#   (set-secret.sh pushover app_token), never in the database nor in the logs.
#   Optional settings (environment or BIN/Lib/.env), see .env.sample.
PUSHOVER_PROVIDER = 'a_Pushover'
PUSHOVER_URL = 'https://api.pushover.net/1/messages.json'
PUSHOVER_TOKEN_SECRET = 'app_token'
PUSHOVER_TIMEOUT = 10           # seconds
PUSHOVER_EMERGENCY = 2          # priority repeated until acknowledged
# limits of the Pushover API
_PUSHOVER_TITLE_MAX = 250
_PUSHOVER_MESSAGE_MAX = 1024

def _intSetting(strName,intDefault,intMin,intMax):
    # integer setting from the environment, default if missing or out of range
    strValue = os.environ.get(strName, "").strip()
    if strValue == "":
        return intDefault
    try:
        intValue = int(strValue)
    except ValueError:
        intValue = None
    if intValue is None or intValue < intMin or intValue > intMax:
        writeMessage('   -- ' + strName + '=' + repr(strValue) + ' ignored (expected ' + str(intMin)
                     + ' to ' + str(intMax) + '), default ' + str(intDefault) + ' used', Fore.RED)
        return intDefault
    return intValue

# Notification.Priority (table NotificationPriority) -> Pushover priority:
#   1 URGENT -> 2 emergency, repeated until acknowledged
#   2 MODERATE -> 1 high, once, no acknowledgement
#   3 LOW -> 0 normal
# Replaced by UHIST_PUSHOVER_PRIORITY_MAP, e.g. '1:2,2:1,3:0'. A priority missing
# from the map gets PUSHOVER_DEFAULT_PRIORITY.
PUSHOVER_PRIORITY_MAP = {1: 2, 2: 1, 3: 0}
PUSHOVER_DEFAULT_PRIORITY = 0

def _pushoverPriorityMap():
    strValue = os.environ.get('UHIST_PUSHOVER_PRIORITY_MAP', '').strip()
    if strValue == "":
        return PUSHOVER_PRIORITY_MAP
    dictMap = {}
    try:
        for strPair in strValue.split(','):
            strKey, strPriority = strPair.split(':')
            intPriority = int(strPriority)
            if intPriority < -2 or intPriority > 2:
                raise ValueError(strPair)
            dictMap[int(strKey)] = intPriority
    except ValueError:
        writeMessage('   -- UHIST_PUSHOVER_PRIORITY_MAP=' + repr(strValue) + ' ignored (expected e.g. '
                     + "'1:2,2:1,3:0', priorities -2 to 2), default map used", Fore.RED)
        return PUSHOVER_PRIORITY_MAP
    return dictMap

def pushoverPriority(bolBackToNormal=False,intNotifPriority=None):
    # Pushover priority of a message:
    #   return to normal: UHIST_PUSHOVER_NORMAL_PRIORITY (default 0, normal);
    #   notification: its Notification.Priority, through the map above;
    #   no notification (WatchDog): UHIST_PUSHOVER_WATCHDOG_PRIORITY (default 2, emergency).
    if bolBackToNormal:
        return _intSetting('UHIST_PUSHOVER_NORMAL_PRIORITY', 0, -2, 2)
    if intNotifPriority is not None:
        return _pushoverPriorityMap().get(intNotifPriority, PUSHOVER_DEFAULT_PRIORITY)
    return _intSetting('UHIST_PUSHOVER_WATCHDOG_PRIORITY', PUSHOVER_EMERGENCY, -2, 2)

def _maskKey(strKey):
    # only the last 4 characters of a Pushover key are displayed
    return '...' + strKey[-4:] if len(strKey) > 4 else '...'

def sendPushover(strUserKey,strTitle,strMessage,intPriority=None):
    # send a push notification to a Pushover user; True if Pushover accepted it.
    # Never raises: a failure is logged and the other recipients are still notified.
    strUserKey = (strUserKey or "").strip()
    strUser = _maskKey(strUserKey)
    try:
        strToken = read_secret('pushover', PUSHOVER_TOKEN_SECRET)
    except Exception as e:
        writeMessage('   -- Pushover not sent to ' + strUser + ': ' + str(e), Fore.RED, True, True, True, True)
        return False

    if intPriority is None:
        intPriority = pushoverPriority()
    dictData = {
        'token': strToken,
        'user': strUserKey,
        'title': (strTitle or 'uHistorian')[:_PUSHOVER_TITLE_MAX],
        'message': (strMessage or 'Notification from uHistorian')[:_PUSHOVER_MESSAGE_MAX],
        'priority': intPriority,
    }
    if intPriority == PUSHOVER_EMERGENCY:
        # repeated every 'retry' seconds until acknowledged, for at most 'expire' seconds
        dictData['retry'] = _intSetting('UHIST_PUSHOVER_RETRY', 60, 30, 10800)
        dictData['expire'] = _intSetting('UHIST_PUSHOVER_EXPIRE', 3600, 30, 10800)
    strSound = os.environ.get('UHIST_PUSHOVER_SOUND', '').strip()
    if strSound != "":
        dictData['sound'] = strSound

    request = urllib.request.Request(PUSHOVER_URL, data=urllib.parse.urlencode(dictData).encode('utf-8'),
                                     method='POST')
    try:
        with urllib.request.urlopen(request, timeout=PUSHOVER_TIMEOUT) as response:
            dictResult = json.loads(response.read().decode('utf-8'))
    except urllib.error.HTTPError as e:
        # 4xx: request refused (invalid user key or token...), the reason is in the body
        try:
            lstErrors = json.loads(e.read().decode('utf-8')).get('errors', [])
        except Exception:
            lstErrors = []
        writeMessage('   -- Pushover refused for ' + strUser + ' (HTTP ' + str(e.code) + '): '
                     + '; '.join(str(x) for x in lstErrors), Fore.RED, True, True, True, True)
        return False
    except Exception as e:
        writeMessage('   -- Pushover not sent to ' + strUser + ': ' + type(e).__name__ + ': ' + str(e),
                     Fore.RED, True, True, True, True)
        return False

    if dictResult.get('status') != 1:
        writeMessage('   -- Pushover refused for ' + strUser + ': '
                     + '; '.join(str(x) for x in dictResult.get('errors', [])), Fore.RED, True, True, True, True)
        return False
    writeMessage('   -- Pushover sent to: ' + strUser + ' (priority ' + str(intPriority) + ')', Fore.YELLOW)
    return True

# Telegram notifications
#   Contact: SMSProvider = 'a_Telegram', ContactSMS = the Telegram chat id (a number,
#   negative for a group, or @channelname). The person must first open the bot in Telegram
#   and press Start, otherwise Telegram refuses the message (HTTP 403).
#   Bot token: secret file UHIST_SECRETS_DIR/telegram/bot_token
#   (set-secret.sh telegram bot_token), never in the database nor in the logs.
TELEGRAM_PROVIDER = 'a_Telegram'
TELEGRAM_URL = 'https://api.telegram.org/bot%s/sendMessage'
TELEGRAM_TOKEN_SECRET = 'bot_token'
TELEGRAM_TIMEOUT = 10           # seconds
_TELEGRAM_MESSAGE_MAX = 4096    # limit of the Telegram API
_TELEGRAM_CHAT_RE = re.compile(r'^(-?[0-9]{1,20}|@[A-Za-z][A-Za-z0-9_]{4,31})$')

def telegramSilent(bolBackToNormal=False,intNotifPriority=None):
    # a return to normal and a LOW notification (Notification.Priority 3) arrive without sound
    return bool(bolBackToNormal) or intNotifPriority == 3

def sendTelegram(strChatId,strTitle,strMessage,bolSilent=False):
    # send a message to a Telegram chat; True if Telegram accepted it.
    # Never raises: a failure is logged and the other recipients are still notified.
    # The bot token is part of the URL: it is never logged, and exception texts are not displayed.
    strChatId = (strChatId or "").strip()
    strChat = _maskKey(strChatId)
    if not _TELEGRAM_CHAT_RE.match(strChatId):
        writeMessage('   -- Telegram not sent to ' + strChat + ': invalid chat id (a number or @channel expected)',
                     Fore.RED, True, True, True, True)
        return False
    try:
        strToken = read_secret('telegram', TELEGRAM_TOKEN_SECRET)
    except Exception as e:
        writeMessage('   -- Telegram not sent to ' + strChat + ': ' + str(e), Fore.RED, True, True, True, True)
        return False

    # plain text (no parse_mode): the content of a message is never interpreted as markup
    strText = (strMessage or 'Notification from uHistorian')
    if strTitle:
        strText = strTitle + '\n\n' + strText
    dictData = {
        'chat_id': strChatId,
        'text': strText[:_TELEGRAM_MESSAGE_MAX],
        'disable_notification': bool(bolSilent),
    }
    request = urllib.request.Request(TELEGRAM_URL % strToken, data=json.dumps(dictData).encode('utf-8'),
                                     headers={'Content-Type': 'application/json; charset=utf-8'},
                                     method='POST')
    try:
        with urllib.request.urlopen(request, timeout=TELEGRAM_TIMEOUT) as response:
            dictResult = json.loads(response.read().decode('utf-8'))
    except urllib.error.HTTPError as e:
        # 4xx: request refused (bot not started by the user, wrong token...), the reason is in the body
        try:
            strReason = str(json.loads(e.read().decode('utf-8')).get('description', ''))
        except Exception:
            strReason = ''
        writeMessage('   -- Telegram refused for ' + strChat + ' (HTTP ' + str(e.code) + '): ' + strReason,
                     Fore.RED, True, True, True, True)
        return False
    except Exception as e:
        writeMessage('   -- Telegram not sent to ' + strChat + ': ' + type(e).__name__,
                     Fore.RED, True, True, True, True)
        return False

    if dictResult.get('ok') is not True:
        writeMessage('   -- Telegram refused for ' + strChat + ': ' + str(dictResult.get('description', '')),
                     Fore.RED, True, True, True, True)
        return False
    writeMessage('   -- Telegram sent to: ' + strChat, Fore.YELLOW)
    return True

def _sendBySMTP(strTo,msg,strKind,strAppName):
    # send one message by SMTP; True if the server accepted it. Never raises: the failure
    # is logged (journal and Messages page) and the other recipients are still notified
    try:
        s = openSMTP()
        try:
            s.sendmail(strEmailFrom, strTo, msg.as_string())
        finally:
            s.close()
    except Exception as e:
        strError = strKind + ' not sent to ' + strTo + ': ' + type(e).__name__ + ': ' + str(e)
        writeMessage('   -- ' + strError, Fore.RED, True, True, True, True)
        writeMessToDB(strError[:1000], 3, strAppName)
        return False
    writeMessage('   -- ' + strKind + ' sent to: ' + strTo, Fore.YELLOW, True, True, True, True)
    return True

def sendMailSMS(rowDB,strCondition,strSQL,intApp=1):
    # False only when messages failed and none was delivered: the caller can try again
    # without sending duplicates to recipients already reached
    lstSent = []
    strAppName = 'Notification' if intApp==2 else 'WatchDog'
    
    # get contacts email address
    dBase.execute(strSQL)
    rowContacts = dBase.fetchall()
    # get the recipients string
    for rowContact in rowContacts:
    
        # initialize message objects
        # assign mail parameters depending on the application
        if intApp==1:           # from WatchDog
            strMsg = strMess            
            strMsgSMS = strSMSMess
            strSubj = strEmailSubject
        elif intApp==2:         # from Notification
            if rowDB.SMSTopic != None:
                strMsgSMS = rowDB.SMSTopic + '\n' + strCondition
            else:
                strMsgSMS = "Notification from uHistorian: " + '\n' + strCondition
            if rowDB.EmailMessage != None:
                strMsg = rowDB.EmailMessage + '\n' + '\n' + strCondition  + '\n' + '\n' 
            else:
                strMsg = "See the condition below: " + '\n' + '\n' + strCondition  #'\n' + '\n' 
                
            strSubj = rowDB.EmailSubject
            
        # send a Pushover push notification; the e-mail below is still sent (#101)
        if rowContact.ContactSMS != None and rowContact.ContactSMS != "" and rowContact.SMSProvider == PUSHOVER_PROVIDER:
            # a return to normal (Notif.py: '... back to NORMAL') is not an emergency
            bolBackToNormal = intApp==2 and strCondition is not None and 'back to NORMAL' in strCondition
            # importance chosen on the notification page (Notification.Priority); none for WatchDog
            intNotifPriority = getattr(rowDB, 'Priority', None) if intApp==2 else None
            lstSent.append(sendPushover(rowContact.ContactSMS,strSubj,strMsgSMS,pushoverPriority(bolBackToNormal,intNotifPriority)))

        # send a Telegram message; the e-mail below is still sent
        if rowContact.ContactSMS != None and rowContact.ContactSMS != "" and rowContact.SMSProvider == TELEGRAM_PROVIDER:
            bolBackToNormal = intApp==2 and strCondition is not None and 'back to NORMAL' in strCondition
            intNotifPriority = getattr(rowDB, 'Priority', None) if intApp==2 else None
            lstSent.append(sendTelegram(rowContact.ContactSMS,strSubj,strMsgSMS,telegramSilent(bolBackToNormal,intNotifPriority)))

        # send a 'mail' SMS for some service providers
        if rowContact.ContactSMS != None and rowContact.ContactSMS != "" and rowContact.SMSProvider not in ('a_CellModem', PUSHOVER_PROVIDER, TELEGRAM_PROVIDER):
            strSMSTo = rowContact.ContactSMS + '@' + rowContact.SMSProvider
            msg = MIMEMultipart()
            msg.set_unixfrom('author')
            msg.attach(MIMEText(strMsgSMS))
            msg['To'] = strSMSTo
            msg['From'] = strEmailFrom
            msg['Subject'] = strSubj
            lstSent.append(_sendBySMTP(strSMSTo, msg, 'SMS', strAppName))
            time.sleep(2)
        
        # send a 'real' SMS using hardware cellular modem
        if rowContact.ContactSMS != None and rowContact.ContactSMS != "" and rowContact.SMSProvider == 'a_CellModem':
            try:
                sendSMSwMMCLI(rowContact.ContactSMS,strMsgSMS)
                lstSent.append(True)
            except Exception as e:
                writeMessage('   -- SMS not sent by the modem: ' + str(e), Fore.RED, True, True, True, True)
                writeMessToDB('SMS not sent by the modem: ' + str(e)[:900], 3, strAppName)
                lstSent.append(False)
            # sendSMSwMMCLI("+15149193000",strMsgSMS)

        if rowContact.ContactEmail != None and rowContact.ContactEmail != "" and rowContact.SMSProvider != 'a_CellModem':
            strEmailTo = rowContact.ContactEmail
            msg = MIMEMultipart()
            msg.set_unixfrom('author')
            msg.attach(MIMEText(strMsg))
            msg['To'] = strEmailTo
            msg['From'] = strEmailFrom
            msg['Subject'] = strSubj
            lstSent.append(_sendBySMTP(strEmailTo, msg, 'Email', strAppName))
            time.sleep(2)

    return any(lstSent) or not lstSent
        
def sendSMSwMMCLI(strCellNumber,strMessage):
    # send SMS text message using the mmcli utility
    
    # get the modem id
    strModem = subprocess.check_output('mmcli -L', shell=True, text=True)    
                                                   
    if strModem == 'No modems were found':
        writeMessage('   -- No modems were found... exit the function.' + strEmailTo,Fore.RED)
        return
    else:
        strModemId = strModem[41]
        writeMessage('   -- Modem found: ' + str(strModemId))

    # enable the modem
    result = get_modeminfo(strModemId)
    if 'registered' in result:
        writeMessage('   -- Modem enabled...')
    else:    
        strCommand = 'mmcli -m ' + strModemId + ' -e'
        result = subprocess.check_output(strCommand, shell=True, text=True)
        writeMessage('   -- Modem has been enabled...')

    # create the message
    strSendString = "text='" + strMessage + "',number='" + strCellNumber + "'"
    strCommand = 'mmcli -m ' + strModemId + ' --messaging-create-sms="' + strSendString + '"'
    try:    
        result = subprocess.check_output(strCommand, shell=True, text=True)
        strNewMessageId = result.rsplit('/')[-1]
        writeMessage('   -- ' + result.rstrip())
    except:
        writeMessage('   -- Error creating the message')
                 
    #send the message
    strCommand = "mmcli -s " + strNewMessageId.rstrip() + " --send"
    try:
        result = subprocess.check_output(strCommand, shell=True, text=True)
        writeMessage('   -- ' + result.rstrip())
    except:
        writeMessage('   -- Error sending the message')
        
    # delete the message    
    strCommand = "mmcli -m " + strModemId + " --messaging-delete-sms=" + strNewMessageId.rstrip()
    try:
        result = subprocess.check_output(strCommand, shell=True, text=True)  
        writeMessage('   -- ' + result.rstrip())
    except:
        writeMessage('   -- Error deleting the message')
        # writeMessage('   -- ' + result.stdout)       

def get_modeminfo(strModemid):
    result = subprocess.run(['mmcli', '-m', '0'], capture_output=True, text=True)
    output = result.stdout
    
    # Extraire le texte du SMS de la sortie
    for line in output.split('\n'):
        if 'state:' in line:
            return line.split('state: ')[1]
          
    return None    

def FormatVal(varValue,intDigit):
    if intDigit == 0:
        strVal = format(varValue,'.0f')
    elif intDigit == 1:
        strVal = format(varValue,'.1f')
    elif intDigit == 2:
        strVal = format(varValue,'.2f')
    elif intDigit == 3:
        strVal = format(varValue,'.3f')
    elif intDigit == 4:
        strVal = format(varValue,'.4f')
    elif intDigit == 5:
        strVal = format(varValue,'.5f')
    else:
        strVal = varValue
    return strVal

def replaceNonAscii(strString):
    strClean = ''.join(char for char in strString if ord(char) < 128)
    return strClean

def SetVariableFromParameters():
    global strEmailFrom
    global strSMTPServer
    global strSMTPPort
    global strSMTPUser
    global strSMTPPass
    global strSMSMess
    global strMess
    global strEmailSubject
    global strCurDateTime
    global strCurTime
    global bolCheckModule
    global bolCheckTag
    global intFrequency
    global intFrequencyMSE
    global bolModuleFail

    # define the current time
    strCurTime=time.strftime('%H:%M:%S', time.localtime())
    strCurDateTime=time.strftime('%d-%b-%Y %H:%M:%S', time.localtime())

    # Email params
    strSQL = "SELECT * FROM ConfigEmail"
    dBase.execute(strSQL)
    rowsConfig = dBase.fetchall()
    bolModuleFail = False
    strMess = ""
    
    for rowConfig in rowsConfig:
        strEmailFrom = rowConfig.EmailFrom 
        strSMTPServer =  rowConfig.SMTPServer 
        strSMTPPort = rowConfig.SMTPPort
        strSMTPUser = rowConfig.SMTPUser
        strSMTPPass = rowConfig.SMTPPassword
        strSMSMess = rowConfig.SMSTopic
        strMess = rowConfig.EmailMessage
        strEmailSubject = rowConfig.EmailSubject
        bolCheckModule = rowConfig.WatchDogModule
        bolCheckTag = rowConfig.WatchDogTag
        intFrequency = rowConfig.WatchDogFrequency
        intFrequencyMSEC = rowConfig.WatchDogFrequency * 1000 * 60
        # The SMTP password is never displayed: only whether it is set
        writeMessage('STMPSrv: ' + str(strSMTPServer) + ', strSMTPPort: ' + str(strSMTPPort) + ', SMTPUser: ' + str(strSMTPUser) + ', SMTPPass: ' + ('(set)' if strSMTPPass else '(not set)'))
        writeMessage('Frequency: ' + str(intFrequency))
        writeMessage('Check Modules: ' + str(bolCheckModule))
        writeMessage('Check Tags: ' + str(bolCheckTag))
        # print('')   
        
def convToMinutes(intFrequency,strFreqUnit):

    if strFreqUnit=='Minutes':
        intFreqValue = intFrequency
    elif strFreqUnit=='Hours':
        intFreqValue = intFrequency*60
    elif strFreqUnit=='Days':
        intFreqValue = intFrequency*60*24
    
    return intFreqValue        

def convToSeconds(intFrequency,strFreqUnit):
    intFreqValue = "Unknown"
    if strFreqUnit=='Seconds':
        intFreqValue = intFrequency
    elif strFreqUnit=='Minutes':
        intFreqValue = intFrequency*60
    elif strFreqUnit=='Hours':
        intFreqValue = intFrequency*3600
    elif strFreqUnit=='Days':
        intFreqValue = intFrequency*3600*24
    
    return intFreqValue    
    
def updateValInTagSnapshot(intTagID,strTimeStamp,dblValue):
    try:
        # built the SQL string
        strSQL = "UPDATE TagSnapshot SET TimeStamp='" + strCurDateTime + "', Value=" + str(dblValue) + " WHERE TagID=" + str(intTagID)
        # execute the SQL string
        dBase.execute(strSQL)
        cnxn.commit()
    except:
        writeMessToDB("Cannot update value in TagSnapshot (updateValInTagSnapshot).",3,"Calc")
        writeMessage("Cannot update value in TagSnapshot (updateValInTagSnapshot).",'\033[31;1m')
        pass    
        
def updateValInTagSnapshotV2(intTagID,dblValue,dblSignal,intDeviceID=0):
    # Update the tag values and timestamp
    strSQL = "UPDATE TagSnapshot SET TimeStamp=FORMAT(GETDATE(),'yyyy-MM-dd HH:mm:ss'), Value=" + str(dblValue) + ", Signal=" + str(dblSignal) + " WHERE TagID=" + str(intTagID)
    # print(strSQL)
    dBase.execute(strSQL)
    cnxn.commit()
    # update the LastAlive field for the modules
    strSQL = "UPDATE Device SET LastAlive=FORMAT(GETDATE(),'yyyy-MM-dd HH:mm:ss') WHERE DeviceID=" + str(intDeviceID)
    # print(strSQL)
    dBase.execute(strSQL)
    cnxn.commit()            

def nz(varValue,varRetVal):
    if varValue == None:
        return varRetVal
    else:
        return varValue

def GetTagUnit2(intTagID):
    # get the tag value and unit
    if intTagID == None:
        return "None"                        
    strSQL = "SELECT Value,EngUnit,DisplayDigits FROM vwTagSnapShot_Tags WHERE TagID=" + str(intTagID)
    dBase.execute(strSQL)
    rowTag = dBase.fetchone()
    
    if rowTag.Value is None:
        strValue = "NA"
    else:
        strValue = str(round(rowTag.Value,rowTag.DisplayDigits))
        
    return  strValue + " " + nz(rowTag.EngUnit,"")
    
def GetTagValue(intTagID):
    # get the tag value and unit
    if intTagID == None:
        return "None"
    strSQL = "SELECT Value FROM TagSnapshot WHERE TagID=" + str(intTagID)
    dBase.execute(strSQL)
    rowTag = dBase.fetchone()
    # return the tag value
    return rowTag.Value   

def GetTagVal(strTagName):
    # get the tag value and unit
    strSQL = "SELECT Value FROM vwTagSnapShot_Tags WHERE TagName='" + strTagName + "'"
    dBase.execute(strSQL)
    rowTag = dBase.fetchone()
    return str(rowTag.Value)

def GetTagValByID(intTagID):
    # get the tag value and unit
    strSQL = "SELECT Value,DisplayDigits FROM vwTagSnapShot_Tags WHERE TagID=" + str(intTagID)
    #print(strSQL)
    dBase.execute(strSQL)
    rowTag = dBase.fetchone()
    if rowTag.Value == None:
        return "None"
    else:
        return str(round(rowTag.Value,rowTag.DisplayDigits))

def GetTagUnit(rowDB):
    # get the tag value and unit
    strSQL = "SELECT Value,EngUnit,DisplayDigits FROM vwTagSnapShot_Tags WHERE TagID=" + str(rowDB.TagID)
    dBase.execute(strSQL)
    rowTag = dBase.fetchone()
    if rowTag.Value == None:
        return "None"
    else:
        return str(round(rowTag.Value,rowTag.DisplayDigits)) + " " + nz(rowTag.EngUnit," ")
    
def getTagName(intTagID):
    # get the tag name
    strSQL = "SELECT TagName FROM vwTagSnapShot_Tags WHERE TagID=" + str(intTagID)
    dBase.execute(strSQL)
    rowTag = dBase.fetchone()
    return rowTag.TagName
    
def getTagIDFromSensor(strSensorName):
    # get the tag value and unit
    strSQL = "SELECT TagID FROM Tags WHERE SensorName='" + strSensorName + "'"
    dBase.execute(strSQL)
    rowTag = dBase.fetchone()
    if rowTag:
        return rowTag.TagID
    else:
        return 0    
                    
def setTagValue(strTagName,dblValue):
    strSQL = "UPDATE vwTagSnapShot_Tags SET Value=" + str(dblValue) + ",Signal=" + str(dblValue) + ",TimeStamp=FORMAT(GETDATE(),'yyyy-MM-dd HH:mm:ss') WHERE TagName='" + strTagName + "'"
    #print(strSQL)
    # execute the SQL string
    dBase.execute(strSQL)
    cnxn.commit()        

def setTagValueTagID(intTagID,dblValue):
    strSQL = "UPDATE tagSnapshot SET Value=" + str(dblValue) + ",Signal=" + str(dblValue) + ",TimeStamp=FORMAT(GETDATE(),'yyyy-MM-dd HH:mm:ss') WHERE TagID=" + str(intTagID)
    #print(strSQL)
    # execute the SQL string
    dBase.execute(strSQL)
    cnxn.commit()        

def insertTagData(intTagID,dblValue):
    try:
        # built the SQL string
        strSQL = "INSERT INTO TagData (TagID,Value,Signal,TimeStamp) VALUES (" + str(intTagID) + "," + str(dblValue) + "," + str(dblValue) + ",FORMAT(GETDATE(),'yyyy-MM-dd HH:mm:ss'))"
        # execute the SQL string
        dBase.execute(strSQL)
        cnxn.commit()
    except:
        writeMessage('  >> insertTagData() - Error writing to Database.', Fore.RED,True,True,True,True)    
        
def resetTotalizer(intTagID):
    # reset the totalizer  
    strSQL = "UPDATE TagSnapshot SET Value=0, LastTotalTimeStamp=NULL WHERE TagID=" + str(intTagID)
    # execute the SQL string
    dBase.execute(strSQL)
    cnxn.commit()
    
def correctTime(strDateTime):
    strToday=datetime.strftime(datetime.now(),'%Y-%m-%d')
    strAll=strToday + strDateTime[10:19]
    objdate = datetime.strptime(strAll,'%Y-%m-%d %H:%M:%S')
    return objdate       
        
def getNowBetweenStartEnd(rowDB):        
    if  datetime.now().strftime("%H:%M:%S") >= rowDB.STime and datetime.now().strftime("%H:%M:%S") <= rowDB.ETime:
        # print("Time IN RANGE")
        return True
    else:
        # print("Time NOT IN RANGE")
        return False

def writeEventHistory(intNotifID,intStatus,strCondMess,intAction,intEventCode=1,intOtherID=0):
    try:
        # built the SQL string
        if intAction == 0:
            strSQL = "INSERT INTO EventViewer (EventCode,NotificationID,StatusCode,OtherID,ConditionString,TimeStamp,StartTime) VALUES (" + str(intEventCode) + "," + str(intNotifID) + "," + str(intStatus) + "," + str(intOtherID) + ",'" + strCondMess + "',FORMAT(GETDATE(),'yyyy-MM-dd HH:mm:ss'),FORMAT(GETDATE(),'yyyy-MM-dd HH:mm:ss'))"
        elif intAction == 1:
            strSQL = "UPDATE EventViewer SET StatusCode=" + str(intStatus) + " ,TimeStamp=FORMAT(GETDATE(),'yyyy-MM-dd HH:mm:ss') WHERE EventID=(SELECT MAX(EventID) FROM EventViewer WHERE NotificationID=" + str(intNotifID) + ")"
        elif intAction == 2:
            strSQL = "UPDATE EventViewer SET StatusCode=" + str(intStatus) + ",TimeStamp=FORMAT(GETDATE(),'yyyy-MM-dd HH:mm:ss'),EndTime=FORMAT(GETDATE(),'yyyy-MM-dd HH:mm:ss') WHERE EventID=(SELECT MAX(EventID) FROM EventViewer WHERE NotificationID=" + str(intNotifID) + ")"
        
        # replace None by Null
        strSQL = strSQL.replace('None','Null')    
        
        print(strSQL)
        # execute the SQL string
        dBase.execute(strSQL)
        cnxn.commit()
    except:
        writeMessage('  >> Error writing to the EventViewer history.', Fore.RED,True,True,True,True)    
        
def computeSignalToValue(dblSignal,strEquation):
    if strEquation != None:
        intMarkPos = strEquation.find("SignalVal") 
        if intMarkPos >= 0:
            # replace the tag string by its value
            strEquation = strEquation.replace("SignalVal",str(dblSignal))
            # evaluation the formula or the subroutine    
            dblResult = eval(strEquation)
            return dblResult
        else:
            return dblSignal
    else:
        return dblSignal

# equations already reported as refused: (tag, equation), so that a bad equation is
# logged once and not at every reading (an MQTT tag can receive a message per second)
_setBadEquations = set()

def convertSignalToValue(dblSignal, strEquation, strTag=""):
    # Value of a tag computed from its signal with Tags.SignalToValueEq (SignalEq.py).
    #   no equation (None or empty): the value is the signal itself
    #   bad equation (refused, division by zero, result not finite...): the error is
    #   logged once per tag and equation, and None is returned: the caller then does
    #   not update the tag rather than store a wrong value.
    # Never raises and never touches the database: the interfaces call it inside their
    # own transaction (OpenWeather writes its 7 tags in one transaction).
    try:
        return SignalEq.evaluate(dblSignal, strEquation)
    except SignalEq.EquationError as e:
        tplKey = (strTag, str(strEquation))
        if tplKey not in _setBadEquations:
            if len(_setBadEquations) < 1000:
                _setBadEquations.add(tplKey)
            writeMessage('  >> SignalToValueEq of ' + str(strTag) + ' refused (' + str(e)
                         + '), equation: ' + str(strEquation) + ' - the tag is not updated',
                         Fore.RED, True, True, True, True, True)
        return None

def getTagInfoFromSensorName(strSensorName):
    strSQL = "SELECT TagID,SignalToValueEq From Tags WHERE SensorName='" + strSensorName + "'"
    # execute the SQL string
    dBase.execute(strSQL)
    rowTag = dBase.fetchone()  
    try:
        return rowTag.TagID,rowTag.SignalToValueEq
    except:
        return None,None        
        
def updateInterfaceStatus(strInterfaceName,intStatus):
    strSQL = "UPDATE Interface SET ErrorStatus=" + str(intStatus) + " WHERE InterfaceName='" + strInterfaceName + "'"
    #print(strSQL)
    # execute the SQL string
    dBase.execute(strSQL)
    cnxn.commit()        

def updateInterfaceError(strInterfaceName,strErrorMessage):
    strSQL = "UPDATE Interface SET ErrorMessage='" + strErrorMessage + "' WHERE InterfaceName='" + strInterfaceName + "'"
    #print(strSQL)
    # execute the SQL string
    dBase.execute(strSQL)
    cnxn.commit()            

# Size of the descriptive columns of Tags (uhist-srv01, 2026-12-01, #107). CreateTag() cuts
# these texts to that size, like LEFT(text, size): a long MQTT topic in the description
# must not make SQL Server refuse the tag ("String or binary data would be truncated").
# TagName and InstrumentTag are never cut: they identify the tag (the caller refuses them).
TAG_TEXT_LIMITS = {"Description": 100, "DescriptionShort": 15, "EngUnit": 15}

def _left(value, length):
    # LEFT(value, length) for a text; anything else (None, number) is kept as is
    return value[:length] if isinstance(value, str) else value

def CreateTag(strTagName,strDescription,strShortDesc,strDataType,strUnits,intDigit,intDataSource,intScan,strInstrumentTag,intZero,intSpan,intTypical):
    # Insert a new tag. intDataSource: DataSource.DataSourceID of the tag's source
    # (1 measured, 2 calculated, 4 totalizer, 5 OPC UA, MQTT: from the DataSource table).
    # Parameterized query: the name, description and instrument tag can come from an
    # MQTT topic, never concatenated into the SQL (#71).
    # Tags.[TagType] is no longer written: it is dropped from the database (#98, step 7).
    strDescription = _left(strDescription, TAG_TEXT_LIMITS["Description"])
    strShortDesc = _left(strShortDesc, TAG_TEXT_LIMITS["DescriptionShort"])
    strUnits = _left(strUnits, TAG_TEXT_LIMITS["EngUnit"])
    dBase.execute(
        "INSERT INTO Tags(TagName,Description,DescriptionShort,EngUnit,DataType,"
        "DataSource,ScanState,DisplayDigits,InstrumentTag,Zero,Span,Typical) "
        "VALUES(?,?,?,?,?,?,?,?,?,?,?,?)",
        (strTagName, strDescription, strShortDesc, strUnits, strDataType,
         intDataSource, intScan, intDigit, strInstrumentTag,
         intZero, intSpan, intTypical)
    )
    cnxn.commit()

# END OF FILE        