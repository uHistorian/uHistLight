#################################################################################
#
#   uHistorian test calculated tag function
#
#   Title:      CalcTest.py
#   By:         M.Daigle
#   Date:       December 29, 2016
#
#   Modified by     Date        Comments
#
##################################################################################
import os,sys
import time
import pyodbc
import math
from datetime import datetime

global dBase
global cnxn

# load all mandatory librairies
sys.path.append(("/UHist/BIN/Lib"))  # Linux 
from UHistLib import *
from CalcLib import *

def GetTagVal(strTagName):
    # get the tag value and unit
    strSQL = "SELECT Value FROM vwTagSnapShot_Tags WHERE TagName='" + strTagName + "'"
    dBase.execute(strSQL)
    rowTag = dBase.fetchone()
    return str(rowTag.Value)
        
def Main(strEquation):
    
    try:
        intMarkPos = strEquation.find('#') + 1

        while intMarkPos > 0:
            # find the tagname between # #
            intMarkPos1 = strEquation.find('#') + 1
            intMarkPos = intMarkPos1 + 1
            intMarkPos2 = strEquation.find('#',intMarkPos) 
            strTagName = strEquation[intMarkPos1:intMarkPos2]

            # replace the tag string by its value
            strTagVal = GetTagVal(strTagName)
            strReplString = '#' + strTagName + '#'
            strEquation = strEquation.replace(strReplString,strTagVal)
            
            # get the next # in the equation string
            intMarkPos = strEquation.find('#')

        #print(strEquation)
        dblResult = eval(strEquation)
        print(str(dblResult))
        return dblResult

    except Exception as e:
        strMessage = "ERROR " + str(e).replace("'","|")
        print(strMessage)
        return strMessage
        
if __name__ == "__main__":
        # open SQL Server database connection
    cnxn = pyodbc.connect(strConnectString)
    dBase = cnxn.cursor()
    Main(sys.argv[1])     
    
# END OF PROGRAM