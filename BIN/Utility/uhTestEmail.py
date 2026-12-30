#################################################################################
#
#   uHisotrian test mail connection
#
#   Title:      uhMailTest.py
#   By:         M.Daigle
#   Date:       December 29, 2016
#
#   Modified by     Date        Comments
#
##################################################################################
import os,sys
import smtplib
import time
import pyodbc
from datetime import datetime

global dBase
global cnxn

# Import the email modules
from email.mime.text import MIMEText

# load all mandatory librairies
sys.path.append(("/UHist/BIN/Lib"))  # Linux 
#sys.path.append("C:\\UHist\\BIN\\Lib") # Windows
from UHistLib import *
import UHistLib

# Email params
SetVariableFromParameters()
    
UHistLib.strSubject = "Success Email Test From uHistorian."
UHistLib.strSMSMess = "Success-   Message  From uHistorian. 2012-06-17 23:00:00  ~!@#$%^&*()_+=\|<>//"
UHistLib.strMess = "Success-   Message  From uHistorian. 2012-06-17 23:00:00  ~!@#$%^&*()_+=\|<>//"

sendMailSMS()    
        
sys.stdout.write("Success")
    
# END OF PROGRAM
