#################################################################################
#
#  UHistorian Calculation Sub Routine File
#
#  Title: 	UCalcLib.py
#  By:   	M.Daigle
#  Date:  	January 2, 2016
#
#   Modified by     Date        Comments
#   M.Daigle        19AVR2026   Add the MaxLast24H and MinLast24H functions
#################################################################################

import sys
from math import*
from datetime import datetime
from datetime import timedelta
import random
import pyodbc
# load all mandatory librairies
sys.path.append(("/UHist/BIN/Lib"))  # Linux 
#sys.path.append("C:\\UHist\\BIN\\Lib") # Windows
from UHistLib import *
import UHistLib
   
def CalcSinus(intMultiplier):
    Fs=8000
    f=500
    dt = datetime.now()
    n = int(dt.minute)
    s=sin(2*pi*f*n/Fs)*intMultiplier
    return s
       
def WhiteNoise(intAmplitude):
    random.seed(None)
    dblValue=random.random() * intAmplitude
    return dblValue
        
def GetPassValue(strTagName,intHour, intSecond):
    # this returns a tag value back in time for a number of hours from now.
    cnxn = pyodbc.connect(strConnectString)
    dBase = cnxn.cursor()    
    strSQL = "SELECT TagID FROM Tags WHERE TagName='" + strTagName + "'"
    #print(strSQL)
    dBase.execute(strSQL)
    rowCalcTags = dBase.fetchone() 
    intTagID = rowCalcTags.TagID
    #print('TagID: ' + str(intTagID))
    
    strCurrentTime = format(datetime.now(),"%Y-%m-%d %H:%M:%S")
    #print('Current Time: ' + strCurrentTime)
    strStartTime = format(datetime.now()  - timedelta(hours=intHour) - timedelta(seconds=intSecond),"%Y-%m-%d %H:%M:%S")
    strEndTime = format(datetime.now() - timedelta(hours=intHour) + timedelta(seconds=intSecond),"%Y-%m-%d %H:%M:%S")
    strSQL = "SELECT Value FROM TagData WHERE TimeStamp BETWEEN '" + strStartTime + "' AND '" + strEndTime + "' AND TagID=" + str(intTagID)
    #print(strSQL)
    dBase.execute(strSQL)
    rowCalcTags = dBase.fetchone() 
    if rowCalcTags:
        dblValue = rowCalcTags.Value
    else:
        dblValue=-999999
    #print('dblValue: ' + str(dblValue))
    return dblValue    
    
def GetYesterday(intTagID):
    # this function get the last yesterday's value
    strStartTime = format(datetime.now()  - timedelta(days=1),"%Y-%m-%d 00:00:00")
    strEndTime = format(datetime.now() - timedelta(days=1),"%Y-%m-%d 23:59:59")
    print(strStartTime + ' - ' + strEndTime)
    cnxn = pyodbc.connect(strConnectString)
    dBase = cnxn.cursor()    
    strSQL = "SELECT TOP(1) Value FROM TagData WHERE TagID=" + str(intTagID) + " AND TimeStamp Between '" + strStartTime + "' AND '" + strEndTime + "'"
    #print(strSQL)
    dBase.execute(strSQL)
    rowYesterday = dBase.fetchone() 
    dblLastValue = rowYesterday.Value
    if dblLastValue == None:
        return None
    else:
        return dblLastValue
    
def GetValueFlag(strTagName,intNbrOfValue,dblValue,intOperator=1):
	# this function scroll the last Tag's values and test if values are respecting the requested conditions
	cnxn = pyodbc.connect(strConnectString)
	dBase = cnxn.cursor()    
	strSQL = "SELECT TagID FROM Tags WHERE TagName='" + strTagName + "'"
	#print(strSQL)
	dBase.execute(strSQL)
	rowCalcTags = dBase.fetchone() 
	intTagID = rowCalcTags.TagID
	#print('TagID: ' + str(intTagID))

	strSQL = "SELECT TOP " + str(intNbrOfValue) + " Value FROM TagData WHERE TagID=" + str(intTagID) + " ORDER BY TimeStamp DESC"
	#print(strSQL)
	dBase.execute(strSQL)
	rowCalcTags = dBase.fetchall() 
  
	nCountCheck=0
	
    # scroll the collected values
	for rowCalcTag in rowCalcTags:
        # is Value < dblValue (intOperator=1)
		if intOperator==1:
			if rowCalcTag.Value < dblValue:
				nCountCheck = nCountCheck + 1
				
        # is Value > dblValue (intOperator=2)
		if intOperator==2:
			if rowCalcTag.Value > dblValue:
				nCountCheck = nCountCheck + 1 
				
        # is Value = dblValue (intOperator=3)
		if intOperator==3:
			if rowCalcTag.Value == dblValue:
				nCountCheck = nCountCheck + 1
	#print('nCountCheck: ' + str(nCountCheck))	
	if nCountCheck == intNbrOfValue:
		return 1
        
	return 0    
    
def GetAvgValue(strTagName,intTimeSpanType=1,intTimeSpan=1):
    # this function return the average value for a period of time
    cnxn = pyodbc.connect(strConnectString)
    dBase = cnxn.cursor()    
    strSQL = "SELECT TagID FROM Tags WHERE TagName='" + strTagName + "'"
    #print(strSQL)
    dBase.execute(strSQL)
    rowCalcTags = dBase.fetchone() 
    intTagID = rowCalcTags.TagID
    #print('TagID: ' + str(intTagID))
    #print('intTimeSpanType: ' + str(intTimeSpanType))
    # last x hours
    if intTimeSpanType==1:
        strStartTime = format(datetime.now()  - timedelta(hours=intTimeSpan),"%Y-%m-%d %H:%M:%S")
        strEndTime = format(datetime.now(),"%Y-%m-%d %H:%M:%S")
    # yesterday
    elif intTimeSpanType==2:
        strStartTime = format(datetime.now()  - timedelta(days=intTimeSpan),"%Y-%m-%d 00:00:00")
        strEndTime = format(datetime.now(),"%Y-%m-%d 00:00:00")
    # last weeks
    elif intTimeSpanType==3:
        strStartTime = format(datetime.now()  - timedelta(weeks=intTimeSpan),"%Y-%m-%d 00:00:00")
        strEndTime = format(datetime.now(),"%Y-%m-%d 00:00:00")
    # since the begining of the day
    elif intTimeSpanType==4:
        strStartTime = format(datetime.now(),"%Y-%m-%d 00:00:00")
        strEndTime = format(datetime.now(),"%Y-%m-%d %H:%M:%S")
    else:
        return -99999
        
    #print('strStartTime: ' + strStartTime)
    #print('strEndTime: ' + strEndTime)
    
    strSQL = "SELECT AVG(Value) As AvgValue FROM TagData WHERE TimeStamp BETWEEN '" + strStartTime + "' AND '" + strEndTime + "' AND TagID=" + str(intTagID)
    #print(strSQL)
    dBase.execute(strSQL)
    rowCalcTags = dBase.fetchone() 
    
    if rowCalcTags.AvgValue!=None:
        dblAvgVal = rowCalcTags.AvgValue
    else:
        dblAvgVal=-99999

    #print('dblAvgVal: ' + str(dblAvgVal))
    return dblAvgVal       
        
def GetCount(intTagID):
    # this function return the average value for a period of time
    cnxn = pyodbc.connect(strConnectString)
    dBase = cnxn.cursor()    
    strSQL = "SELECT  Value FROM TagSnapshot WHERE TagID=" + str(intTagID) 
    #print(strSQL)
    dBase.execute(strSQL)
    rowTagVal = dBase.fetchone() 

    if rowTagVal:
        if rowTagVal.Value > 0:
            return 1
        else:
            return 0
            
def GetDockDistance(strTagName):
    # this function return 0 or 1 based on the LIDAR distance
    cnxn = pyodbc.connect(strConnectString)
    dBase = cnxn.cursor()    
    strSQL = "SELECT Value FROM vwTagsSnapshot_TOT WHERE TagName='" + strTagName + "'"
    #print(strSQL)
    dBase.execute(strSQL)
    rowCalcTags = dBase.fetchone() 
    
    # if the distance is lower than 50 cm, there's a truck
    if rowCalcTags.Value < 50:
        return 1
    else:
        return 0
        
def ChangeFromTag(strTagName):
    # this function return 0 or 1 base on a tag value
    cnxn = pyodbc.connect(strConnectString)
    dBase = cnxn.cursor()    
    strSQL = "SELECT Value FROM vwTagsSnapshot_TOT WHERE TagName='" + strTagName + "'"
    #print(strSQL)
    dBase.execute(strSQL)
    rowCalcTags = dBase.fetchone() 
    
    return rowCalcTags.Value

def MaxLast24H(strTagName):
    # this function get the maximum value for the last 24 hours
    cnxn = pyodbc.connect(strConnectString)
    dBase = cnxn.cursor()    
    strSQL = "SELECT MAX(Value) AS MaxValueLast24h FROM vwTagsTagData_ForCalc WHERE TagName='" + strTagName + "' AND Timestamp >= DATEADD(HOUR, -24, GETDATE());"
    print(strSQL)
    dBase.execute(strSQL)
    rowCalcTags = dBase.fetchone() 
    
    return rowCalcTags.MaxValueLast24h

def MinLast24H(strTagName):
    # this function get the minimum value for the last 24 hours
    cnxn = pyodbc.connect(strConnectString)
    dBase = cnxn.cursor()    
    strSQL = "SELECT MIN(Value) AS MinValueLast24h FROM vwTagsTagData_ForCalc WHERE TagName='" + strTagName + "' AND Timestamp >= DATEADD(HOUR, -24, GETDATE());"
    #print(strSQL)
    dBase.execute(strSQL)
    rowCalcTags = dBase.fetchone() 
    
    return rowCalcTags.MinValueLast24h  

def SetWindDirString(strTagNameWindDir):
    # this function set the wind direction string from the wind dir angle (integer)
    cnxn = pyodbc.connect(strConnectString)
    dBase = cnxn.cursor()    
    strSQL = "SELECT Value FROM vwTagSnapShot_Tags WHERE TagName='" + strTagNameWindDir + "';"
    #print(strSQL)
    dBase.execute(strSQL)
    rowCalcTags = dBase.fetchone() 
    intWindDir = rowCalcTags.Value

    dsWindDir = 0
    if intWindDir <=45 or intWindDir >= 315:
        dsWindDir = 1
    elif intWindDir >45 or intWindDir <= 135:
        dsWindDir = 2
    elif intWindDir >135 or intWindDir <= 225:
        dsWindDir = 3
    elif intWindDir >225 or intWindDir < 315:
        dsWindDir = 4    

    return dsWindDir     