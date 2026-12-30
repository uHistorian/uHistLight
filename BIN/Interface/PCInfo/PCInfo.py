#################################################################################
#
#   uHistorian PCInfo interface
#   Reads the host PC parameters (RAM, CPU, disk) and writes them to the
#   uHistorian tags. Runs as an Ubuntu service.
#
#   Title:      PCInfo.py
#   By:         M.Daigle
#   Date:       December 2020
#
#   Modified by     Date        Comments
#   M.Daigle        07FEB2022   Use uHistorian module directly by scrolling active
#   M.Daigle        22JUL2023   Update license management
#   M.Daigle        26APR2024   Some updates
#   M.Daigle        30NOV2026   Review: explicit imports, single commit with rollback,
#                               parameterized SQL, server-side timestamp, CPU counter
#                               priming, DB reconnection, errors logged to file and DB
#
##################################################################################

import sys
import time
import shutil
import psutil
import pyodbc
import schedule
from colorama import Fore

# load all mandatory libraries
sys.path.append("/UHist/BIN/Lib")  # Linux

from UHistLib import *
import UHistLib

GB = 2**30

# the timestamp is set by SQL Server (same convention as UHistLib: no dependency on the OS locale)
SQL_UPDATE = ("UPDATE vwTagSnapShot_Tags SET Value=?, "
              "TimeStamp=FORMAT(GETDATE(),'yyyy-MM-dd HH:mm:ss') "
              "WHERE InstrumentTag=?")

class PCInfo:

    def initInterface(self):

        try:
            # prime the CPU counter: the first call always returns 0.0
            psutil.cpu_percent(interval=None)

            # print start statements
            writeMessage("**** ***** ***** ***** ***** ***** ***** **** **** *****", '\033[44m')
            writeMessage("****                                               *****", '\033[44m')
            writeMessage("****      uHistorian PCInfo Interface              *****", '\033[44m')
            writeMessage("****      Startup Time: " + time.strftime('%d-%b-%Y %H:%M:%S') + "       *****", '\033[44m')
            writeMessage("****                                               *****", '\033[44m')
            writeMessage("**** ***** ***** ***** ***** ***** ***** **** **** *****", '\033[44m')
            writeMessage("")

        except Exception as e:
            writeMessage("ERROR in program initialization... - " + str(e).replace("'", "|"), Fore.RED, True, True, True, True)

    def runInterface(self):

        try:
            # RAM and CPU usage (%)
            pctRAM = psutil.virtual_memory().percent
            pctCPU = psutil.cpu_percent(interval=None)
            # disk usage (GB)
            total, used, free = shutil.disk_usage("/")

            values = {
                'PC_pctRAM':    pctRAM,
                'PC_pctCPU':    pctCPU,
                'PC_totalDisk': round(total / GB, 1),
                'PC_usedDisk':  round(used / GB, 1),
                'PC_freeDisk':  round(free / GB, 1),
            }

            writeMessage('')
            writeMessage('RAM used: ' + str(values['PC_pctRAM']) + ' %')
            writeMessage('CPU used: ' + str(values['PC_pctCPU']) + ' %')
            writeMessage('Total Disk: ' + str(values['PC_totalDisk']) + ' GB')
            writeMessage('Used Disk: ' + str(values['PC_usedDisk']) + ' GB')
            writeMessage('Free Disk: ' + str(values['PC_freeDisk']) + ' GB')

            writeMessage('>>> Data write to DB <<<<', Fore.RED)
            # update the corresponding tags
            for strTag, dblValue in values.items():
                UHistLib.dBase.execute(SQL_UPDATE, dblValue, strTag)
                if UHistLib.dBase.rowcount == 0:
                    writeMessage('Tag not found: ' + strTag, Fore.YELLOW, True, True, True, True)
            # single commit: all tags are updated or none
            UHistLib.cnxn.commit()

        except Exception as e:
            strMessage = "ERROR in program execution... - " + str(e).replace("'", "|")
            writeMessage("****************", '\033[31;1m')
            writeMessage(strMessage, Fore.RED, True, True, True, True)
            writeMessage("****************", '\033[31;1m')
            try:
                UHistLib.cnxn.rollback()
            except Exception:
                pass
            # lost DB connection (or never opened): try to reconnect for the next cycle
            if isinstance(e, (pyodbc.Error, AttributeError)):
                try:
                    UHistLib.SetDBConnection()
                except Exception:
                    pass
            writeMessToDB(strMessage, 2, 'PCInfo')


# ##### MAIN PROCEDURE TO EXECUTE FROM THE CONSOLE ######
# uncomments lines for Linux or for testing in Windows

if __name__ == "__main__":

    intScheduleTime = 60  # seconds
    intLoopTime = 0.5     # seconds

    # open the DB connection if nothing else did it
    if not hasattr(UHistLib, 'dBase'):
        UHistLib.SetDBConnection()

    objProgram = PCInfo()
    objProgram.initInterface()

    # first run
    objProgram.runInterface()

    ##### infinite loop block

    # create process schedule
    schedule.every(intScheduleTime).seconds.do(objProgram.runInterface)

    # start infinite while loop
    while True:
        schedule.run_pending()
        time.sleep(intLoopTime)
