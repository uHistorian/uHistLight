#################################################################################
#
#   uHistorian (c) 2020-2026 - PolyForm Shield License 1.0.0, see LICENSE
#
#   Title:      BackupAlert.py
#   By:         M.Daigle
#   Date:       27DEC2026
#
#   Sends the errors of the nightly backup to the contacts of WatchDog (e-mail,
#   Pushover, Telegram...). Started by systemd when uhist-backup.service fails.
#
##################################################################################
import socket
import sys

sys.path.append(("/UHist/BIN/Lib"))  # Linux
from UHistLib import *
import UHistLib

SetDBConnection()
SetVariableFromParameters()

UHistLib.dBase.execute("SELECT MessageLog FROM MessageLog WHERE AppName='Backup' AND MessageCode=3 AND TimeStamp>=? ORDER BY TimeStamp",
                       (datetime.now() - timedelta(hours=1),))
lstError = [row.MessageLog for row in UHistLib.dBase.fetchall()]
UHistLib.cnxn.commit()
if not lstError:
    lstError = ['The backup stopped: see journalctl -u uhist-backup']

UHistLib.strEmailSubject = 'uHistorian - Backup problem on ' + socket.gethostname()
UHistLib.strMess = '\n'.join(lstError)
UHistLib.strSMSMess = UHistLib.strMess
if not sendMailSMS(None, None, "SELECT * FROM Contact WHERE SendErrorMail=1", 1):
    print('The message reached nobody', file=sys.stderr, flush=True)
    sys.exit(1)
