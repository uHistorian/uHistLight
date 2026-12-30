#################################################################################
#
#   Multilingual Text Message API
#
#   Title:      TextLib.py
#   By:         M.Daigle
#   Date:       January 4, 2020
#
#   Modified by     Date        Comments
#   R.Ouellet       DEC2026     Connection through wait_for_database(): at boot,
#                               waits for SQL Server instead of failing (#125)
#   M.Daigle        27DEC2026   End the transaction after the read (PostgreSQL)
#
##################################################################################
import os,sys
import time
import shutil
import pyodbc

global dBase
global cnxn

# import SCollect files
from Config import * 

# open SQL Server database connection, waiting for SQL Server if it is still
# starting (boot, #125): every service opens its first connection here
cnxn = wait_for_database()
dBase = cnxn.cursor()

def getText(intTextID):
    # get the 
    strSQL="SELECT * FROM TextLib WHERE ID=" + str(intTextID)
    # execute the SQL string
    dBase.execute(strSQL)
    rowText = dBase.fetchone()
    cnxn.commit()       # this connection must not stay "idle in transaction"
    # return the appropriate message
    if LANGUAGE_CODE=='en':
        return rowText.txtEN
    elif LANGUAGE_CODE=='fr':
        return rowText.txtFR    
    elif LANGUAGE_CODE=='sp':
        return rowText.txtSP
    else:
        return rowText.txtEN
    
    
    
    
    