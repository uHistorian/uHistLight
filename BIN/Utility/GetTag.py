#!/usr/bin/env python3
#################################################################################
#
#  	uHistorian Get Tag value continously
#
#  	Title:  	GetTag.py
#  	By:     	M.Daigle
#  	Date:   	March 8th, 2020
#
#  	Modified by     Date		Comments
#
##################################################################################
#
import os,sys
import time
import shutil
import pyodbc
import schedule
import threading

import random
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

# load all mandatory librairies
sys.path.append(("/UHist/BIN/Lib"))  # Linux 

from UHistLib import *
from Config import * 
from TextLib import *

# open SQL Server database connection
SetDBConnection()
strFunction = ''
strTag = ''
dblInterval = 0

try:
    try:
        if len(sys.argv)>1:
            strFunction = sys.argv[1]
            strTag = sys.argv[2]
            dblInterval = float(sys.argv[3])
    except:
        pass

    if strFunction not in ('-s','-h') or strFunction == None:
        strFunction = '-h'
        
    if strFunction == '-h':
        print('')
        print('')
        print('uHISTORIAN TAG VALUE CONTINUOUS DISPLAY')
        print('***************************************')
        print('')
        print('This utility displays continuously the requested tag value.')
        print('The utility should be called as follow')
        print('')
        print('   ./GetTag.exe -s TagName or TagID interval(in seconds)')
        print('   example: ./GetTag.exe -s UH:SINUSOID:15sec.cv 1')
        print('')
        print('')
        sys.exit()
        
    if dblInterval == 0.0 or dblInterval == None or type(dblInterval) != float:
        dblInterval = 5.0 # seconds

    if strTag.isnumeric():
        strSQLSrch = "SELECT * FROM vwTagSnapShot_Tags WHERE TagID=" + str(strTag)
    else:
        strSQLSrch = "SELECT * FROM vwTagSnapShot_Tags WHERE TagName='" + strTag + "'"

    print('')
    print(Fore.RED + 'Press <Ctrl>C to stop the program')
    print('')
        
    while True:
        dBase.execute(strSQLSrch)
        rowTag = dBase.fetchone()
        print(' >>>> Tag (' + str(rowTag.TagID) + ') ' + rowTag.TagName + ' Value = ' + str(rowTag.Value) + ' ' + rowTag.EngUnit + '  TimeStamp = ' + str(rowTag.TimeStamp))
        time.sleep(dblInterval)

except Exception as e:
    exc_type, exc_value, exc_traceback = sys.exc_info()        
    strMessage = "ERROR in SetTag... - " + str(e).replace("'","|") + ", LINE NO.: " + str(exc_traceback.tb_lineno).replace("'","|")    
    print(Fore.RED + "****************")
    print(Fore.RED + strMessage )
    print(Fore.RED + "****************")
        
####   E N D   O F   F I L E   ####
    
