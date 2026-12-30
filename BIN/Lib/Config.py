###########################################################################
#
#  uHistorian Utility Configuration  File
#
#  Title: 	Config.py
#  By:   	M.Daigle
#  Date:  	January 10, 2014
#
#  Modified by      Date      Comments
#  R.Ouellet        NOV2026   Phase 1 — secrets read from the environment
#                             (BIN/Lib/.env), no password in the code;
#                             ODBC Driver 18 on Linux (#54)
#  R.Ouellet        NOV2026   Servers: one secret file per SQL login,
#                             /etc/uhistorian/<login> (#54)
#  R.Ouellet        NOV2026   pyodbc connection pooling disabled: on Linux,
#                             unixODBC reuses a closed connection with its
#                             session (#67, #68)
#  R.Ouellet        NOV2026   read_secret(): passwords of the other accounts
#                             (MQTT), /etc/uhistorian/<category> (#69)
#  R.Ouellet        NOV2026   Login of the services uhdb_service by default;
#                             no development account any more (#57)
#  R.Ouellet        NOV2026   ConfigError: configuration errors carry exit code
#                             78, not restarted by systemd (#78)
#  R.Ouellet        NOV2026   Secret category pushover: application token of
#                             the Pushover notifications (#101)
#  R.Ouellet        NOV2026   SQL passwords in their own subdirectory,
#                             /etc/uhistorian/sql/<login>: each component has
#                             its own directory of secrets
#  R.Ouellet        DEC2026   wait_for_database(): at boot, the services start
#                             before SQL Server accepts connections (#125)
#  M.Daigle         DEC2026   Secret category openweather: API key of the
#                             OpenWeather interface (openweather/api_key)
#  M.Daigle         20DEC2026 Secret category telegram: bot token of the Telegram
#                             notifications (telegram/bot_token)
#  M.Daigle         26DEC2026 UHIST_DB_ENGINE: PostgreSQL as an alternative to SQL Server
#                             (Raspberry Pi prototype)
#  M.Daigle         26DEC2026 PostgreSQL: columns read by name in any case (DbPg.py)
###########################################################################
#
#  Database settings come from environment variables, loaded from
#  BIN/Lib/.env (see BIN/Lib/.env.sample). Variables already defined in the
#  environment (systemd EnvironmentFile, test session...) take precedence.
#
#    UHIST_DB_ENGINE          sqlserver (default) or postgresql
#    UHIST_DB_PORT            PostgreSQL only, default: 5432
#    UHIST_DB_SERVER          default: localhost
#    UHIST_DB_NAME            default: UHIST (postgresql: uhist)
#    UHIST_DB_USER            default: uhdb_service (login of the services, #57)
#    UHIST_DB_PASSWORD        password of UHIST_DB_USER — required, see below
#    UHIST_DB_REST_USER       default: UHIST_DB_USER      (Flask REST APIs)
#    UHIST_DB_REST_PASSWORD   default: password of UHIST_DB_USER
#    UHIST_DB_DRIVER          default: ODBC Driver 18 for SQL Server
#                             (postgresql: PostgreSQL Unicode)
#    UHIST_DB_ENCRYPT         default: yes
#    UHIST_DB_TRUST_SERVER_CERTIFICATE  default: yes (self-signed certificate)
#    UHIST_SECRETS_DIR        default: /etc/uhistorian
#    UHIST_LOG_DIR            default: /UHist/LOG (Linux), BIN/LOG (Windows)
#
#  Password of a login, first found:
#    1. the variable (UHIST_DB_PASSWORD...) — environment or BIN/Lib/.env:
#       development workstation, test session;
#    2. the file UHIST_SECRETS_DIR/sql/<login>, e.g.
#       /etc/uhistorian/sql/uhdb_service, which holds the password only —
#       servers (root:uhsecrets, 640; directory sql/ 750).
#       With postgresql the directory is pgsql/ instead of sql/.
#
#  Names starting with "_" are internal: they are not exported by
#  "from Config import *".
###########################################################################

import os
import re as _re
import sys as _sys
import time as _time
from pathlib import Path as _Path

try:
    from dotenv import load_dotenv as _load_dotenv
except ImportError:          # python-dotenv not installed: environment variables only
    _load_dotenv = None

# No ODBC connection pooling (#68). pyodbc enables it by default and, on Linux,
# unixODBC then hands a closed connection back with its session unchanged
# (temporary #tables, SET options, SESSION_CONTEXT): #TmpCalc of Calc survived
# from one cycle to the next (#67). Windows resets the session, Linux does not.
# pyodbc reads this flag at the first connection of the process: every component
# imports Config.py (for its connection string) before connecting.
try:
    import pyodbc as _pyodbc
except ImportError:          # component without database access
    _pyodbc = None
if _pyodbc is not None:
    _pyodbc.pooling = False

# Explicit path: under mod_wsgi or systemd, the current directory is not BIN/Lib
_ENV_FILE = _Path(__file__).resolve().parent / ".env"
if _load_dotenv is not None:
    _load_dotenv(_ENV_FILE)  # does not override variables already in the environment


# Exit code of a configuration error (EX_CONFIG, sysexits.h): no password, secret
# file unreadable... Restarting cannot fix it: the .service files set
# RestartPreventExitStatus=78, so that systemd does not restart a service every 10 s.
# A database still starting is not a configuration error: it keeps exit code 1.
EXIT_CONFIG_ERROR = 78


class ConfigError(RuntimeError):
    """
    Configuration error found by Config.py. It is raised while Config.py is imported,
    so a service cannot import this class to catch it: it checks `exit_code` instead
    (see BIN/Main/Calc.py) and exits with that code.
    """
    exit_code = EXIT_CONFIG_ERROR


def _env(name, default=None):
    value = os.environ.get(name, "").strip()
    return value if value else default


_SECRETS_DIR = _Path(_env("UHIST_SECRETS_DIR", "/etc/uhistorian"))

# Database engine
strDBEngine = _env("UHIST_DB_ENGINE", "sqlserver").lower()
if strDBEngine not in ("sqlserver", "postgresql"):
    raise ConfigError("UHIST_DB_ENGINE must be sqlserver or postgresql, not " + repr(strDBEngine))
_POSTGRESQL = strDBEngine == "postgresql"

# SQL login passwords: their own subdirectory, like the other secrets (mqtt/, web/, rest/)
_SQL_SECRETS_DIR = _SECRETS_DIR / ("pgsql" if _POSTGRESQL else "sql")


def _secret_file(login, required=True, path=None):
    """
    Password stored in UHIST_SECRETS_DIR/sql/<login> (servers), None if there is none.
    An unreadable file is an error for a required password, and is ignored for an
    optional one (REST, Dev): e.g. uhadmin running the integrated tests is not a
    member of uhsecrets and does not need the REST account.
    `path` replaces UHIST_SECRETS_DIR/sql/<login> (read_secret: a category subdirectory).
    """
    path = path or _SQL_SECRETS_DIR / login
    try:
        value = path.read_text(encoding="utf-8").strip()
    except FileNotFoundError:
        return None
    except PermissionError:
        if not required:
            return None
        raise ConfigError(
            "No permission to read " + str(path) + " (expected root:uhsecrets, mode 640: "
            "the account running this program must be a member of the uhsecrets group)."
        )
    return value if value else None


def _password_of(variable, login, default=None):
    """
    Password of `login`: the variable (environment or .env), then the secret file,
    then `default`. With a default, the password is optional (REST, Dev accounts).
    """
    value = _env(variable)
    if value is None:
        value = _secret_file(login, required=default is None)
    if value is None:
        value = default
    return value


def _required_password(variable, login):
    value = _password_of(variable, login)
    if value is None:
        raise ConfigError(
            "No password for " + login + ": set " + variable + " (environment, or "
            + str(_ENV_FILE) + " created from .env.sample) or create the file "
            + str(_SQL_SECRETS_DIR / login) + "."
        )
    return value


# Categories of non-SQL secrets, each in its own subdirectory of UHIST_SECRETS_DIR.
# "sql" is not one of them: SQL passwords are read only through _secret_file().
# A name read from the database (DataSourceInstance.Config, editable by the web page)
# then cannot designate an SQL password: with "User": "uHistService" and its own
# "Broker", a configuration would otherwise send the SQL password to any server.
_SECRET_CATEGORIES = ("mqtt", "pushover", "openweather", "telegram")

# Name of a secret file: one path component, no hidden file, no ".."
_SECRET_NAME = _re.compile(r"[A-Za-z0-9][A-Za-z0-9._@-]*")


def secret_path(category, name):
    """
    Path of the secret `name` of `category`: UHIST_SECRETS_DIR/<category>/<name>,
    e.g. /etc/uhistorian/mqtt/uhmqtt_subscribe.
    ConfigError (a RuntimeError) if the category is unknown or the name is not one
    plain file name.
    """
    if category not in _SECRET_CATEGORIES:
        raise ConfigError("Unknown secret category " + repr(category)
                           + ": " + ", ".join(_SECRET_CATEGORIES) + ".")
    if not isinstance(name, str) or not _SECRET_NAME.fullmatch(name) or ".." in name:
        raise ConfigError("Invalid secret name " + repr(name)
                           + ": letters, digits and . _ @ - only, one file name.")
    return _SECRETS_DIR / category / name


def read_secret(category, name):
    """
    Password of a non-SQL account (e.g. MQTT, Pushover token): the file
    UHIST_SECRETS_DIR/<category>/<name>, which holds the password only — servers:
    root:uhsecrets, 640, in a directory of its own (never the SQL passwords). On the
    workstation, UHIST_SECRETS_DIR (environment or .env) points to a local directory.
    ConfigError (a RuntimeError) if the category or name is invalid, or the file is
    missing, empty or unreadable.
    """
    path = secret_path(category, name)
    value = _secret_file(name, required=True, path=path)
    if value is None:
        raise ConfigError("No secret " + name + ": create the file " + str(path)
                           + " (root:uhsecrets, mode 640) with: bash "
                           "/UHist/BIN/Utility/uhsecret.sh " + category + " " + name)
    return value


def _odbc_value(value):
    # ODBC: a value in braces may contain ; and = — a closing brace is doubled
    return "{" + value.replace("}", "}}") + "}"


def _connection_string(user, password):
    if _POSTGRESQL:
        return (
            "DRIVER={" + strDBDriver + "};"
            "SERVER=" + strDBServer + ";"
            "PORT=" + _env("UHIST_DB_PORT", "5432") + ";"
            "DATABASE=" + strDBName + ";"
            "UID=" + user + ";"
            "PWD=" + _odbc_value(password) + ";"
        )
    return (
        "DRIVER={" + strDBDriver + "};"
        "SERVER=" + strDBServer + ";"
        "DATABASE=" + strDBName + ";"
        "UID=" + user + ";"
        "PWD=" + _odbc_value(password) + ";"
        "Encrypt=" + _env("UHIST_DB_ENCRYPT", "yes") + ";"
        "TrustServerCertificate=" + _env("UHIST_DB_TRUST_SERVER_CERTIFICATE", "yes") + ";"
        "MultipleActiveResultSets=yes"
    )


# Directories — Windows is for development only, production runs on Linux
# strLogDir: folder of the UHistLib_<date>.log files (writeMessage with bolLogFile=True),
# ending with a separator. Before, it was defined on Windows only: on Linux, writeMessage
# hit a NameError, hidden by its bare except, and no log file was ever written.
def _log_dir(windows):
    """
    UHIST_LOG_DIR, or by default BIN/LOG on the Windows workstation and /UHist/LOG on
    Linux (uhservice:uhservice 750, the only folder of the code where the services write,
    PrerequisSysteme.md section 3; ignored by git). Ends with a separator.
    """
    default = os.path.join(os.path.dirname(__file__), "..", "LOG") if windows else "/UHist/LOG"
    return os.path.join(_env("UHIST_LOG_DIR", default), "")


if os.name == "nt":  # Windows
    strYoctoLib = os.path.join(os.path.dirname(__file__), "YoctoSources")
else:  # Linux / Unix
    strYoctoLib = "/UHist/BIN/Lib/YoctoSources"
    strSCollectLogDir = "/UHist/LOG"
strLogDir = _log_dir(os.name == "nt")

# Database
strDBServer = _env("UHIST_DB_SERVER", "localhost")
strDBName = _env("UHIST_DB_NAME", "uhist" if _POSTGRESQL else "UHIST")
strDBDriver = _env("UHIST_DB_DRIVER",
                   "PostgreSQL Unicode" if _POSTGRESQL else "ODBC Driver 18 for SQL Server")
if _POSTGRESQL:
    print("Database engine: PostgreSQL (" + strDBName + " on " + strDBServer + ")",
          file=_sys.stderr, flush=True)
    # row.TagID must work although PostgreSQL returns "tagid"
    import DbPg as _DbPg
    _DbPg.install(_pyodbc)

_user = _env("UHIST_DB_USER", "uhdb_service")
_password = _required_password("UHIST_DB_PASSWORD", _user)
_rest_user = _env("UHIST_DB_REST_USER", _user)

# database connection strings
strConnectString = _connection_string(_user, _password)
strConnectStringRest = _connection_string(
    _rest_user, _password_of("UHIST_DB_REST_PASSWORD", _rest_user, _password))


# Waiting for SQL Server at boot (#125). systemd starts the services after
# mssql-server.service (After=), but that only waits for its process: SQL Server
# accepts connections some seconds later. Without waiting, the first connection
# failed and every service was restarted once by systemd (Restart=on-failure).
def _wait_timeout():
    value = _env("UHIST_DB_WAIT_TIMEOUT", "180")
    if not value.isdigit():
        raise ConfigError("UHIST_DB_WAIT_TIMEOUT must be a number of seconds (0 or more), "
                          "not " + repr(value))
    return int(value)


DB_WAIT_TIMEOUT = _wait_timeout()                               # seconds, 0: one try
DB_WAIT_INTERVAL = 2                                            # seconds between tries
DB_LOGIN_TIMEOUT = 5                                            # seconds, each try


def wait_for_database(connect_string=None, timeout=None, interval=DB_WAIT_INTERVAL):
    """
    Open a connection to SQL Server, trying again every `interval` seconds until it
    succeeds or `timeout` seconds have passed (UHIST_DB_WAIT_TIMEOUT, 180 by default).
    Returns the pyodbc connection. After the timeout, the last pyodbc error is raised:
    the service exits with code 1, and systemd restarts it (not 78, a database that is
    starting is not a configuration error).

    Every pyodbc error is tried again: while it starts, SQL Server refuses the
    connection, then the login, then the database (recovery). A wrong password is tried
    again too: it then shows only after the timeout, with SQL Server's own message.
    """
    connect_string = strConnectString if connect_string is None else connect_string
    timeout = DB_WAIT_TIMEOUT if timeout is None else timeout
    start = _time.monotonic()
    attempt = 0
    while True:
        attempt += 1
        try:
            connection = _pyodbc.connect(connect_string, timeout=DB_LOGIN_TIMEOUT)
        except _pyodbc.Error as error:
            elapsed = _time.monotonic() - start
            if elapsed + interval > timeout:
                print(f"SQL Server ({strDBServer}) not available after {attempt} attempt(s), "
                      f"{elapsed:.0f} s: {error}", file=_sys.stderr, flush=True)
                raise
            if attempt == 1:
                # Once, not at every try: the journal keeps the reason of the wait
                print(f"SQL Server ({strDBServer}) not available, waiting up to "
                      f"{timeout} s: {error}", file=_sys.stderr, flush=True)
            _time.sleep(interval)
            continue
        if attempt > 1:
            print(f"SQL Server ({strDBServer}) available after {attempt} attempts, "
                  f"{_time.monotonic() - start:.0f} s", file=_sys.stderr, flush=True)
        return connection

# Variables
intScanRate = 2000 # in milliseconds
intNotifRate = 1 # in seconds
intFileCycle = 300 #in seconds
intOffSet = 1 #in minutes
intOpenWeatherRate = 30 #900 # seconds

# language variable
LANGUAGE_CODE = 'fr'
