#################################################################################
#
#  	uHistorian Tag Manual Update
#
#  	Title:  	uhSetTag.py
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
strTag = ''
strVal = ''

try:
    try:
        if len(sys.argv)>1:
            strTag = sys.argv[1]
            strVal = sys.argv[2]
        else:
            print('')
            print(Fore.RED + 'Enter proper arguments.')
            print('')
            sys.exit()
    except:
        pass
    
    # show help hint    
    if strTag == '-h' or strTag == '':
        print('')
        print('')
        print('uHISTORIAN SET A TAG SNAPSHOT VALUE')
        print('***********************************')
        print('')
        print('This utility set a tag snaphot value.')
        print('The utility should be called as follow')
        print('')
        print('   ./SetTag.exe TagName or TagID | tag value')
        print('   example: ./SetTag.exe UH:SINUSOID:15sec.cv 120.11')
        print('')
        print('Note:  decimal should be with a point and not a comma.')
        print('')
        print('')
        sys.exit()
            
    # check the tag 
    if strTag.isnumeric():
        strSQL = "SELECT * FROM Tags WHERE TagID=" + str(strTag)
    else:
        strSQL = "SELECT * FROM Tags WHERE TagName='" + strTag + "'"

    dBase.execute(strSQL)
    rowTag = dBase.fetchone()    
    if rowTag == None:
        print('')
        print(Fore.RED + 'This tag does not exist.  Please enter a proper value')
        print('')
        sys.exit()

        
    # test the value
    try:
        intTest = int(float(strVal))
    except:    
        print('')
        print(Fore.RED + 'The value is not numerical.  Please enter a proper value')
        print('')
        sys.exit()
        
    if rowTag.DataType == 'DIGITAL':
        if type(strVal) != int:
            print('')
            print(Fore.RED + 'This tag is DIGITAL and the entry is not an INTEGER.  Please enter a proper value')
            print('')
            sys.exit()
        
    # update the tag value status in the table
    if strTag.isnumeric():
        strSQL = "UPDATE vwTagSnapShot_Tags SET Value=" + str(strVal) + ",TimeStamp=FORMAT(GETDATE(),'yyyy-MM-dd HH:mm:ss') WHERE TagID=" + str(strTag)
        strSQLSrch = "SELECT * FROM vwTagSnapShot_Tags WHERE TagID=" + str(strTag)
    else:
        strSQL = "UPDATE vwTagSnapShot_Tags SET Value=" + str(strVal) + ",TimeStamp=FORMAT(GETDATE(),'yyyy-MM-dd HH:mm:ss') WHERE TagName='" + strTag + "'"
        strSQLSrch = "SELECT * FROM vwTagSnapShot_Tags WHERE TagName='" + strTag + "'"

    # print(strSQL)
    # print(strSQLSrch)
        
    # execute the SQL string
    dBase.execute(strSQL)
    cnxn.commit()            

    dBase.execute(strSQLSrch)
    rowTag = dBase.fetchone()
    
    # format the value
    if rowTag.DataType == 'DIGITAL':
        strFormatVal = str(int(rowTag.Value))
    else:
        strToEval = '"{:10.' + str(rowTag.DisplayDigits) + 'f}".format(' + str(rowTag.Value) + ')'
        strFormatVal = eval(strToEval)
        
    print('')
    print('The tag value has been written successfully.')    
    print('')
    print('    Tag (' + str(rowTag.TagID) + ') ' + rowTag.TagName + ' Value = ' + strFormatVal.strip() + ' ' + rowTag.EngUnit + '  TimeStamp=' + str(rowTag.TimeStamp))
    print('')

except Exception as e:
    exc_type, exc_value, exc_traceback = sys.exc_info()        
    strMessage = "ERROR in SetTag... - " + str(e).replace("'","|") + ", LINE NO.: " + str(exc_traceback.tb_lineno).replace("'","|")    
    print(Fore.RED + "****************")
    print(Fore.RED + strMessage )
    print(Fore.RED + "****************")
       

# EOF  ..........
    
