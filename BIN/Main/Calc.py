#################################################################################
#
#   uHistorian Online Calculation Engine
#
#   Title:      Calc.py
#   By:         M.Daigle
#   Date:       January 2nd, 2016
#
#   Modified by     Date            Comments
#   M.Daigle        April 2026      Parallel calculation via ThreadPoolExecutor
#                                   In-memory cache for calculated and source tags
#                                   Bulk update at end of cycle (1 transaction)
#                                   Per-tag ScanRate (individual frequency)
#                                   Automatic new tag detection (Option A)
#                                   Compatible with ODBC Driver 17 for SQL Server
#                                   No changes to UHistLib.py
#   R.Ouellet       NOV2026         bulkUpdateTagSnapshot: drop #TmpCalc before
#                                   and after use — on Linux, unixODBC pools the
#                                   closed connection without resetting the
#                                   session, so the temp table survived (#54)
#   R.Ouellet       NOV2026         bulkUpdateTagSnapshot: one connection kept
#                                   from one cycle to the next (no pooling since
#                                   #68: a new connection cost ~133 ms per cycle),
#                                   reopened once if it fails
#   M.Daigle      26DEC2026         PostgreSQL: bulk update without #TmpCalc
#                                   (Raspberry Pi prototype)
#
##################################################################################

import sys
import threading
import pyodbc
from datetime import datetime
from concurrent.futures import ThreadPoolExecutor, as_completed

# load all mandatory libraries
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

from CalcLib import *

# ---------------------------------------------------------------------------
# Global lock — prevents writeMessage() output from interleaving between threads
# ---------------------------------------------------------------------------
_print_lock = threading.Lock()

def _safe_writeMessage(msg, color=None):
    """Thread-safe wrapper around writeMessage() from UHistLib."""
    with _print_lock:
        if color:
            writeMessage(msg, color)
        else:
            writeMessage(msg)

# ---------------------------------------------------------------------------
# Utility functions (unchanged)
# ---------------------------------------------------------------------------

def PosVal(strToEval, bolOne=False):
    x = eval(str(strToEval))
    if x < 0:
        return 1 if bolOne else 0
    return x

def DivZero(strToEval):
    x = eval(str(strToEval))
    return 1 if x == 0 else x

# ---------------------------------------------------------------------------
# Global cache — loaded at startup, automatically refreshed
#
# tagCache        : calculated tags  { tagID: { ... } }
# sourceCache     : source tags      { tagName: current_value }
# _lastCacheCheck : datetime of last new-tag check
# _dbTagCount     : number of calculated tags known in DB
# ---------------------------------------------------------------------------
tagCache        = {}
sourceCache     = {}
_lastCacheCheck = None
_dbTagCount     = 0

# How often to check for new/removed tags in DB (seconds)
CACHE_CHECK_INTERVAL = 60

def loadTagCache():
    """
    Loads all calculated tags from DB.
    Called at startup and automatically when a tag count change is detected.
    Preserves NextRun for tags already in cache to avoid disrupting their cycle.
    """
    global tagCache, sourceCache, _lastCacheCheck, _dbTagCount

    writeMessage("Loading tag cache...", '\033[36;1m')

    strSQL = "SELECT * FROM vwTagSnapShot_Tags WHERE DataSource=2 AND ScanState=1"
    UHistLib.dBase.execute(strSQL)
    rows = UHistLib.dBase.fetchall()

    newTagCache    = {}
    allSourceNames = set()

    for row in rows:
        # Extract source tag names from the equation (#TAGNAME#)
        srcNames = []
        eq = row.Equation if row.Equation else ""
        pos = eq.find('#')
        while pos >= 0:
            pos1 = pos + 1
            pos2 = eq.find('#', pos1)
            if pos2 < 0:
                break
            name = eq[pos1:pos2]
            if name:
                srcNames.append(name)
                allSourceNames.add(name)
            pos = eq.find('#', pos2 + 1)

        # Preserve NextRun if the tag was already cached — avoids resetting
        # all timers on a mid-execution reload
        existingNextRun = tagCache.get(row.TagID, {}).get('NextRun', datetime.now())

        newTagCache[row.TagID] = {
            'TagName':  row.TagName,
            'Equation': row.Equation,
            'ScanRate': row.ScanRate if row.ScanRate else 1,
            'NextRun':  existingNextRun,
            'SrcNames': srcNames,
        }

    tagCache    = newTagCache
    _dbTagCount = len(tagCache)

    # Load current values for all source tags
    sourceCache = {}
    if allSourceNames:
        nameList = ",".join(["'" + n + "'" for n in allSourceNames])
        strSQL = "SELECT TagName, Value FROM vwTagSnapShot_Tags WHERE TagName IN (" + nameList + ")"
        UHistLib.dBase.execute(strSQL)
        for row in UHistLib.dBase.fetchall():
            sourceCache[row.TagName] = row.Value

    _lastCacheCheck = datetime.now()

    writeMessage("  -- " + str(len(tagCache)) + " calculated tag(s) loaded.", '\033[36;1m')
    writeMessage("  -- " + str(len(sourceCache)) + " source tag(s) indexed.", '\033[36;1m')
    writeMessage("")

def checkForNewTags():
    """
    Checks every CACHE_CHECK_INTERVAL seconds whether calculated tags
    have been added or deactivated in DB.
    If the count has changed, reloads the cache automatically.
    """
    global _lastCacheCheck, _dbTagCount

    now     = datetime.now()
    elapsed = (now - _lastCacheCheck).total_seconds() if _lastCacheCheck else CACHE_CHECK_INTERVAL + 1

    if elapsed < CACHE_CHECK_INTERVAL:
        return  # not yet time to check

    # Count active calculated tags in DB
    UHistLib.dBase.execute("SELECT COUNT(*) AS cnt FROM vwTagSnapShot_Tags WHERE DataSource=2 AND ScanState=1")
    row          = UHistLib.dBase.fetchone()
    currentCount = row.cnt if row else 0

    if currentCount != _dbTagCount:
        writeMessage(
            "  >> Tag count changed in DB (" + str(_dbTagCount) +
            " -> " + str(currentCount) + ") — reloading cache...",
            '\033[36;1m'
        )
        loadTagCache()
    else:
        # No change — update timestamp only
        _lastCacheCheck = now

def refreshSourceValues():
    """
    Refreshes source tag values in a single DB read.
    Called once per cycle, before the parallel calculation pass.
    """
    global sourceCache
    if not sourceCache:
        return
    nameList = ",".join(["'" + n + "'" for n in sourceCache.keys()])
    strSQL = "SELECT TagName, Value FROM vwTagSnapShot_Tags WHERE TagName IN (" + nameList + ")"
    UHistLib.dBase.execute(strSQL)
    for row in UHistLib.dBase.fetchall():
        sourceCache[row.TagName] = row.Value

# ---------------------------------------------------------------------------
# Single-tag calculation — runs in its own thread
# Works entirely from in-memory cache — no DB access here
# ---------------------------------------------------------------------------

def calcOneTag(tagID, tagData, srcSnapshot):
    """
    Calculates one tag using a local snapshot of source values (immutable dict).
    No DB access in this function — thread-safe by design.
    Returns (tagID, tagName, result_or_None, error_or_None).
    """
    tagName = tagData['TagName']

    try:
        # Resolve equation placeholders with values from the local snapshot
        strEquation = tagData['Equation']
        for srcName in tagData['SrcNames']:
            val = srcSnapshot.get(srcName)
            strEquation = strEquation.replace('#' + srcName + '#', str(val))

        # Skip if a null or invalid value was detected
        if (strEquation.find('None')    >= 0 or
            strEquation.find('Null')    >= 0 or
            strEquation.find('-999999') >= 0):
            return (tagID, tagName, None, None)

        # Evaluate the formula
        dblResult = eval(strEquation)

        _safe_writeMessage(' Tag: ' + tagName + ' Val: ' + str(dblResult))
        _safe_writeMessage('    -- Equation: ' + strEquation, '\033[33;1m')
        _safe_writeMessage("")

        return (tagID, tagName, dblResult, None)

    except Exception as e:
        errMsg = str(e).replace("'", "|")
        _safe_writeMessage("****************", '\033[31;1m')
        _safe_writeMessage('ERROR WITH TAG: ' + tagName, '\033[31;1m')
        _safe_writeMessage(errMsg, '\033[31;1m')
        _safe_writeMessage("****************", '\033[31;1m')
        if 'float division by zero' not in str(e):
            writeMessToDB('ERROR WITH TAG: ' + tagName + " - " + errMsg, 3, "Calculator")
        return (tagID, tagName, None, errMsg)

# ---------------------------------------------------------------------------
# Bulk update — single transaction for all results in the cycle
# ---------------------------------------------------------------------------

def bulkUpdateTagSnapshot(results):
    """
    Updates TagSnapshot in a single transaction for all calculated tags.
    results : list of (tagID, dblResult)
    """
    if not results:
        return

    strCurDateTime = time.strftime('%d-%b-%Y %H:%M:%S', time.localtime())
    rows = [(tagID, val, strCurDateTime) for tagID, val in results]

    # A failed connection (SQL Server restarted, network cut...) is replaced once:
    # the cycle is not lost. Any other error is logged; the next cycle starts
    # again with a new connection.
    for attempt in (1, 2):
        try:
            _writeSnapshots(_bulkConnection(), rows)
            return
        except Exception as e:
            _closeBulkConnection()
            if attempt == 1 and isinstance(e, pyodbc.Error):
                continue
            _safe_writeMessage("ERROR in bulkUpdateTagSnapshot: " + str(e).replace("'", "|"), '\033[31;1m')
            writeMessToDB("ERROR in bulkUpdateTagSnapshot: " + str(e).replace("'", "|"), 3, "Calculator")
            return


# Connection of bulkUpdateTagSnapshot, kept from one cycle to the next. Without
# ODBC pooling (#68), opening a connection at every cycle cost ~133 ms (TLS and
# login), even on the database server itself. Only the main thread uses it.
_bulkCnxn = None


def _bulkConnection():
    global _bulkCnxn
    if _bulkCnxn is None:
        _bulkCnxn = pyodbc.connect(strConnectString)
    return _bulkCnxn


def _closeBulkConnection():
    """Forget the connection after an error: its state is unknown."""
    global _bulkCnxn
    if _bulkCnxn is not None:
        try:
            _bulkCnxn.close()               # rolls back an unfinished transaction
        except Exception:
            pass
    _bulkCnxn = None


def _writeSnapshots(cnxn, rows):
    """Temp table + bulk insert + join update = 1 transaction."""
    cursor = cnxn.cursor()
    try:
        if strDBEngine == "postgresql":
            # the temp table and the UPDATE ... FROM below are T-SQL
            cursor.executemany("UPDATE TagSnapshot SET Value=?, TimeStamp=? WHERE TagID=?",
                               [(value, ts, tagID) for tagID, value, ts in rows])
            cnxn.commit()
            return
        # The connection is reused: #TmpCalc of a failed cycle may still exist in
        # its session — drop it before creating it, and after use (#67).
        cursor.execute("IF OBJECT_ID('tempdb..#TmpCalc') IS NOT NULL DROP TABLE #TmpCalc")
        cursor.execute("CREATE TABLE #TmpCalc (TagID int, Value float, TS varchar(25))")
        cursor.executemany("INSERT INTO #TmpCalc (TagID, Value, TS) VALUES (?, ?, ?)", rows)
        cursor.execute("""
            UPDATE s
            SET s.Value     = t.Value,
                s.TimeStamp = t.TS
            FROM TagSnapshot s
            INNER JOIN #TmpCalc t ON s.TagID = t.TagID
        """)
        cursor.execute("DROP TABLE #TmpCalc")
        cnxn.commit()
    finally:
        cursor.close()

# ---------------------------------------------------------------------------
# Main class
# ---------------------------------------------------------------------------

class UHCalc:

    # Maximum number of parallel worker threads.
    # Since threads do CPU-only work (no DB access), this can be set higher
    # than in previous versions.
    MAX_WORKERS = 50

    def initVariables(self):
        UHistLib.strCurTime     = time.strftime('%H:%M:%S', time.localtime())
        UHistLib.strCurDateTime = time.strftime('%d-%b-%Y %H:%M:%S', time.localtime())
        SetDBConnection()

    def writeHeader(self):
        writeMessage("**** ***** ***** ***** ***** ***** ***** **** **** *****", '\033[44m')
        writeMessage("****                                               *****", '\033[44m')
        writeMessage("****         UHistorian Calculation Engine         *****", '\033[44m')
        writeMessage("****         Startup Time: " + UHistLib.strCurDateTime + "    *****", '\033[44m')
        writeMessage("****                                               *****", '\033[44m')
        writeMessage("**** ***** ***** ***** ***** ***** ***** **** **** *****", '\033[44m')
        writeMessage("")
        writeMessage("")

    def runUHCalcTask(self):
        try:
            writeMessage("**** ***** ***** ***** ***** ***** ***** **** **** *****")
            writeMessage("****              LOOP START  (parallel+cache)     *****")
            writeMessage("**** ***** ***** ***** ***** ***** ***** **** **** *****")
            writeMessage("")

            now = datetime.now()

            # --- 1. Check whether new tags have been added or removed in DB ---
            checkForNewTags()

            # --- 2. Refresh all source tag values in a single DB read ---
            refreshSourceValues()

            # --- 3. Immutable snapshot of source cache for this cycle ---
            #        Each thread works on this copy — thread-safe
            srcSnapshot = dict(sourceCache)

            # --- 4. Filter tags whose NextRun time has elapsed ---
            tagsToRun = {
                tid: tdata
                for tid, tdata in tagCache.items()
                if tdata['NextRun'] <= now
            }

            writeMessage("  Tags to calculate this cycle: " + str(len(tagsToRun)) + "/" + str(len(tagCache)))
            writeMessage("")

            if not tagsToRun:
                return

            # --- 5. Parallel calculation — no DB access inside threads ---
            results = []

            with ThreadPoolExecutor(max_workers=self.MAX_WORKERS) as executor:
                futures = {
                    executor.submit(calcOneTag, tid, tdata, srcSnapshot): tid
                    for tid, tdata in tagsToRun.items()
                }

                for future in as_completed(futures):
                    try:
                        tagID, tagName, result, error = future.result()
                        if result is not None:
                            results.append((tagID, result))
                            # Update NextRun in the main cache
                            tagCache[tagID]['NextRun'] = datetime.fromtimestamp(
                                now.timestamp() + tagCache[tagID]['ScanRate']
                            )
                    except Exception as e:
                        _safe_writeMessage("UNEXPECTED THREAD ERROR: " + str(e).replace("'", "|"), '\033[31;1m')

            # --- 6. Bulk update — single transaction for the entire cycle ---
            if results:
                bulkUpdateTagSnapshot(results)
                writeMessage("  >> Bulk update: " + str(len(results)) + " tag(s) written to DB.")
                writeMessage("")

        except Exception as e:
            writeMessage("ERROR in runUHCalcTask: " + str(e).replace("'", "|"), '\033[31;1m')
            writeMessToDB("ERROR in Calc execution... - " + str(e).replace("'", "|"), 3, "Calculator")


# ##### MAIN PROCEDURE TO EXECUTE FROM THE CONSOLE ######

intScheduleTime = 1   # seconds
intLoopTime     = 0.5 # seconds

objUHCalc = UHCalc()
objUHCalc.initVariables()
objUHCalc.writeHeader()

# Initial cache load
loadTagCache()

##### TESTING - single execution (uncomment to test, comment out the infinite loop)
objUHCalc.runUHCalcTask()
#####

##### Infinite loop
schedule.every(intScheduleTime).seconds.do(objUHCalc.runUHCalcTask)

bolEndWhile = True
while bolEndWhile:
    schedule.run_pending()
    time.sleep(intLoopTime)
# ######
