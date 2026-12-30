#################################################################################
#
#  uHistorian Notification Open Library Sub Routine File
#
#  Title: 	NotifLib.py
#  By:   	M.Daigle
#  Date:  	January 2, 2020
#
#   Modified by     Date        Comments
#
#################################################################################

import sys, time
from datetime import datetime
from datetime import timedelta
from datetime import date
import threading

# load all mandatory librairies
sys.path.append(("/UHist/BIN/Lib"))  # Linux 
#sys.path.append("C:\\UHist\\BIN\\Lib") # Windows
from UHistLib import *
import UHistLib

class totThread (threading.Thread):
   def __init__(self, threadID, name, intTagID, counter):
      threading.Thread.__init__(self)
      self.threadID = threadID
      self.name = name
      self.counter = counter
      self.intTagID = intTagID
      
   def run(self):
      print ("********************* STARTING " + self.name)
      ResetTotalizer(self.name, self.intTagID)
      print ("********************* ENDING " + self.name)

def ResetTotalizer(thrName,intTagID):
    # wait enough time to cycle the totalizer which is every 30 seconds
    time.sleep(30)
    # reset the totalizer    
    updateValInTagSnapshotV2(intTagID,0,0)
   
def DockEventInit(intDockID):
    # Nexans function instantiate when a docking event starts

    # update dock status digital set tag
    if intDockID==5:    # dock #5
        updateValInTagSnapshotV2(12,1,1)
        
    elif intDockID==6:    # dock #5
        updateValInTagSnapshotV2(17,1,1)        
        
def DockEventEnd(intDockID):
    # Nexans function instantiate when a docking event ends
    
    # update dock status digital set tag
    # and reset the dock timer
    if intDockID==5:    # dock #5
        # update the status tag
        updateValInTagSnapshotV2(12,0,0)
        # update the last loading time tag
        intLoading = GetTagValue(13)
        print('Tag 13: ' + str(intLoading))
        #  the loading time should be > 5 minutes
        # if intLoading != None and intLoading > 5:
        if intLoading != None:
            updateValInTagSnapshotV2(18,intLoading,intLoading)
        # trigger a async thread to reset the totalizer
        threadEnd = totThread(1,'totThread'+str(intDockID),13,1)
        threadEnd.start()
        
    elif intDockID==6:    # dock #6
        # update the status tag
        updateValInTagSnapshotV2(17,0,0)
        # update the last loading time tag
        intLoading = GetTagValue(15)
        print('Tag 15: ' + str(intLoading))
        #  the loading time should be > 5 minutes
        # if intLoading != None and intLoading > 5:
        if intLoading != None:
            updateValInTagSnapshotV2(19,intLoading,intLoading)
        # trigger a async thread to reset the totalizer
        threadEnd = totThread(2,'totThread'+str(intDockID),15,1)
        threadEnd.start()

    
    
    