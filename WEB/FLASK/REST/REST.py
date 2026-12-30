#################################################################################
#
#  	UHistorian REST web service
#
#  	Title:  	REST.py
#  	By:     	M.Daigle
#  	Date:   	October 11, 2016
#
#  	Modified by     Date		Comments
#   M. Daigle       14SEP2021   Change the get_tagseries() for debugging
#   M. Daigle       14MAR2024   Add the get_tagval3() function
#   M. Daigle       10APR2025   Add the get_notifchangestatus() function
#   M. Daigle       03MAY2026   Security hardening: JWT authentication, parameterized
#                               SQL queries, per-request DB connection (thread-safe).
#                               Apache (mod_wsgi) handles HTTPS via REST.wsgi.
#   M. Daigle       24NOV2026   Migration to Ubuntu 24.04 (Python 3.12) and
#                               SQL Server 2025 (ODBC Driver 18):
#   M. Daigle       25NOV2026   Fixed datetime import collision: UHistLib's
#                               "from datetime import datetime" was shadowing
#                               the datetime MODULE via "from UHistLib import *".
#                               Now importing datetime, timedelta, timezone by
#                               name AFTER UHistLib, and using datetime.now(...)
#                               instead of datetime.datetime.now(...).
#   M. Daigle       25NOV2026   /login now authenticates against the Django
#                               custom user table scadmin_scuser (PBKDF2-SHA256
#                               hashes) instead of SQL Server logins. Required
#                               because the Django migration decoupled Django
#                               accounts from SQL Server logins, so end users
#                               exist only in scadmin_scuser from now on.
#                               Service accounts in sys.server_principals are
#                               still used for the DB connection itself
#                               (uhdb_rest).
#
#   R. Ouellet      28NOV2026   JWT secret: UHIST_JWT_SECRET, else
#                               <UHIST_SECRETS_DIR>/rest/jwt_secret
#                               (/etc/uhistorian/rest/jwt_secret, root:uhsecrets
#                               640); errors on stderr (PR #102)
#   R. Ouellet      30NOV2026   Tags.TagType replaced by Tags.DataSource (#98):
#                               /tagdetail/ returns 'datasource' (DataSourceID);
#                               the 'tagtype' field is removed with the TagType
#                               column (PR #106, #108)
#   M. Daigle       10DEC2026   Tags linked to their sensor by Tags.SensorID:
#                               /tagdetail/ reads the sensor name from DeviceSensor
#                               (Tags.SensorName is dropped); 'sensorid' added
#   M. Daigle       27DEC2026   /tagdetail/: 'scanstate' is true/false with PostgreSQL
#                               too (smallint column, bit in SQL Server)
#
##################################################################################
from flask import Flask, request, Response, g
from flask_restful import Resource, Api
from functools import wraps
import json
import os
import sys
import traceback
import jwt
import pyodbc

# change the value for Linux
sys.path.append(("/UHist/BIN/Lib"))  # Linux
from UHistLib import *
import UHistLib

# IMPORTANT: datetime imports must come AFTER "from UHistLib import *".
# UHistLib does "from datetime import datetime" internally; the wildcard
# import pulls that datetime CLASS into our namespace and would shadow the
# datetime MODULE if we imported it earlier. Importing the symbols we need
# by name here, after UHistLib, gives us the correct references.
from datetime import datetime, timedelta, timezone

# ---------------------------------------------------------------------------
# Django password hasher setup
#
# /login validates credentials against Django's auth_user table (same UHIST
# database). Django stores passwords with its own hash format (default is
# PBKDF2-SHA256: "pbkdf2_sha256$iterations$salt$hash"). We use Django's own
# check_password() so that any future hasher upgrade (Argon2, scrypt, etc.)
# keeps working with no code change here.
#
# We don't boot the full Django app — we only need the hashers module.
# A minimal settings.configure() call is enough for check_password() to
# work standalone. All built-in hashers are listed so any legacy password
# format still in the database can be verified.
from django.conf import settings as _django_settings
if not _django_settings.configured:
    _django_settings.configure(
        PASSWORD_HASHERS=[
            'django.contrib.auth.hashers.PBKDF2PasswordHasher',
            'django.contrib.auth.hashers.PBKDF2SHA1PasswordHasher',
            'django.contrib.auth.hashers.Argon2PasswordHasher',
            'django.contrib.auth.hashers.BCryptSHA256PasswordHasher',
            'django.contrib.auth.hashers.ScryptPasswordHasher',
            'django.contrib.auth.hashers.MD5PasswordHasher',
        ],
    )
from django.contrib.auth.hashers import check_password

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------
# IMPORTANT: the JWT secret key is loaded from a file outside the source tree.
# NEVER hardcode the key in the source file (it would end up in Git).
#
# Generate a strong key with:
#   python3 -c "import secrets; print(secrets.token_urlsafe(64))"
#
# The key is read, in this order (same rule as the other secrets of uHistorian,
# Documentation/Deployment/Secrets.md):
#   1. the environment variable UHIST_JWT_SECRET (workstation, tests);
#   2. the file <UHIST_SECRETS_DIR>/rest/jwt_secret, by default
#      /etc/uhistorian/rest/jwt_secret: owner root, group uhsecrets, mode 640.
#      Apache (www-data) reads it as a member of uhsecrets.
# Generate it straight into the file, never displayed (Documentation/Deployment/REST Deployment.md, step 5):
#   sudo install -d -o root -g uhsecrets -m 750 /etc/uhistorian/rest
#   python3 -c "import secrets; print(secrets.token_urlsafe(64))" #     | sudo tee /etc/uhistorian/rest/jwt_secret >/dev/null
SECRETS_DIR = os.environ.get('UHIST_SECRETS_DIR', '/etc/uhistorian')
JWT_SECRET_FILE = os.path.join(SECRETS_DIR, 'rest', 'jwt_secret')
JWT_SECRET = os.environ.get('UHIST_JWT_SECRET', '').strip()
if not JWT_SECRET:
    try:
        with open(JWT_SECRET_FILE, 'r', encoding='utf-8') as f:
            JWT_SECRET = f.read().strip()
        if not JWT_SECRET:
            raise ValueError("JWT secret file is empty")
    except PermissionError:
        print("ERROR: No permission to read " + JWT_SECRET_FILE + " (expected root:uhsecrets, "
              "mode 640; the account running the REST API must be a member of uhsecrets)",
              file=sys.stderr, flush=True)
        sys.exit(1)
    except (OSError, ValueError) as e:
        print("ERROR: Cannot read JWT secret (UHIST_JWT_SECRET or " + JWT_SECRET_FILE + "): "
              + str(e), file=sys.stderr, flush=True)
        sys.exit(1)

JWT_ALGORITHM = 'HS256'
JWT_EXPIRATION_HOURS = 8  # Token valid for 8 hours (adjust as needed)

# ODBC driver name — bumped from 17 to 18 for SQL Server 2025 on Ubuntu 24.04.
# Driver 18 enforces Encrypt=yes by default. Since the local SQL Server
# instance presents its own self-signed cert (not signed by a CA known to
# the Ubuntu trust store), we add TrustServerCertificate=yes to accept it.
# The connection stays encrypted over the loopback regardless.
ODBC_DRIVER = "ODBC Driver 18 for SQL Server"

# start Flask
app = Flask(__name__)
api = Api(app)


# ---------------------------------------------------------------------------
# Per-request DB connection (thread-safe)
#
# The previous code used a single global connection shared by all requests,
# which causes problems as soon as there is any concurrency (mod_wsgi
# daemon threads). Now each HTTP request opens its own connection via
# flask.g, and closes it automatically at the end (teardown_appcontext).
# ---------------------------------------------------------------------------
def get_db():
    """Open (or reuse) a pyodbc connection for the current request."""
    if 'db_cnxn' not in g:
        g.db_cnxn = pyodbc.connect(strConnectStringRest)
        g.db_cursor = g.db_cnxn.cursor()
    return g.db_cursor


@app.teardown_appcontext
def close_db(exception=None):
    """Close the DB connection at the end of each request."""
    cnxn = g.pop('db_cnxn', None)
    g.pop('db_cursor', None)
    if cnxn is not None:
        try:
            cnxn.close()
        except Exception:
            pass


# ---------------------------------------------------------------------------
# JWT authentication
# ---------------------------------------------------------------------------
def generate_token(username):
    """Generate a signed JWT for an authenticated user.

    Uses timezone-aware UTC datetimes (datetime.utcnow() is deprecated
    in Python 3.12 / Ubuntu 24.04).
    """
    now = datetime.now(timezone.utc)
    payload = {
        'username': username,
        'exp': now + timedelta(hours=JWT_EXPIRATION_HOURS),
        'iat': now
    }
    return jwt.encode(payload, JWT_SECRET, algorithm=JWT_ALGORITHM)


def verify_token(token):
    """Verify a JWT and return the payload, or None if invalid/expired."""
    try:
        return jwt.decode(token, JWT_SECRET, algorithms=[JWT_ALGORITHM])
    except jwt.ExpiredSignatureError:
        return None
    except jwt.InvalidTokenError:
        return None


def token_required(f):
    """
    Decorator: requires a valid 'Authorization: Bearer <token>' header.
    Returns 401 otherwise.
    """
    @wraps(f)
    def decorated(*args, **kwargs):
        auth_header = request.headers.get('Authorization', '')
        if not auth_header.startswith('Bearer '):
            return Response(
                json.dumps({'error': 'Missing or invalid Authorization header'}),
                status=401, mimetype='application/json'
            )
        token = auth_header.split(' ', 1)[1].strip()
        payload = verify_token(token)
        if payload is None:
            return Response(
                json.dumps({'error': 'Invalid or expired token'}),
                status=401, mimetype='application/json'
            )
        request.jwt_payload = payload
        return f(*args, **kwargs)
    return decorated


# ---------------------------------------------------------------------------
# Authentication endpoint: POST /login -> JWT
# Replaces the previous /authenticate/<user>/<pwd>/ endpoint, which exposed
# credentials in the URL (logged by proxies, browser history, etc.).
# ---------------------------------------------------------------------------
class Login(Resource):
    """
    POST /login
    Body JSON : {"username": "...", "password": "..."}
    Response  : {"token": "...", "expires_in": 28800}
    """
    def post(self):
        data = request.get_json(silent=True) or {}
        username = data.get('username', '')
        password = data.get('password', '')

        if not username or not password:
            return Response(
                json.dumps({'error': 'username and password required'}),
                status=400, mimetype='application/json'
            )

        # Validate credentials against the Django custom user table.
        # The project uses a custom user model (scadmin.SCUser) instead of
        # Django's default auth_user, so the table is scadmin_scuser.
        # Django users are NOT SQL Server logins: Django creates and maintains
        # its own user accounts (hashed with PBKDF2-SHA256 by default). We
        # query the table using the service account (strConnectStringRest)
        # and verify the password with Django's own check_password() for
        # compatibility with any hasher upgrade.
        try:
            cursor = get_db()
            cursor.execute(
                "SELECT password, is_active FROM scadmin_scuser WHERE username = ?",
                (username,)
            )
            row = cursor.fetchone()
            if row is None or not row.is_active:
                return Response(
                    json.dumps({'error': 'Invalid credentials'}),
                    status=401, mimetype='application/json'
                )
            if not check_password(password, row.password):
                return Response(
                    json.dumps({'error': 'Invalid credentials'}),
                    status=401, mimetype='application/json'
                )
        except Exception:
            # Any DB or hashing failure → do not leak the reason to the client,
            # but write it to the site's error log (stderr, Apache ErrorLog):
            # e.g. "Login failed for user 'uhdb_rest'" when its password in
            # /etc/uhistorian/sql/uhdb_rest does not match the SQL login.
            # The traceback holds neither the password typed nor the stored hash.
            print("ERROR: /login failed for user " + repr(username) + ":", file=sys.stderr)
            traceback.print_exc(file=sys.stderr)
            sys.stderr.flush()
            return Response(
                json.dumps({'error': 'Authentication error'}),
                status=500, mimetype='application/json'
            )

        token = generate_token(username)
        return Response(
            json.dumps({'token': token, 'expires_in': JWT_EXPIRATION_HOURS * 3600}),
            status=200, mimetype='application/json'
        )


# ---------------------------------------------------------------------------
# Business endpoints (all protected by @token_required)
# All SQL queries now use parameter binding (prevents SQL injection)
# ---------------------------------------------------------------------------
class get_taggroup(Resource):
    @token_required
    def get(self):
        try:
            cursor = get_db()
            cursor.execute("SELECT GroupID, Name FROM TagGroup")
            rowTagGroups = cursor.fetchall()
            strJSON = []
            for rowTagGroup in rowTagGroups:
                strJSON.append({'groupid': rowTagGroup.GroupID, 'groupname': rowTagGroup.Name})
            return Response(json.dumps({'results': strJSON}), mimetype='application/json')
        except Exception:
            return Response(json.dumps({'results': []}), status=500, mimetype='application/json')


class get_taggrouptag(Resource):
    @token_required
    def get(self, groupid):
        try:
            cursor = get_db()
            strSQL = ("SELECT GroupID,TagID,TagName,Value,TimeStamp,EngUnit,"
                      "DisplayDigits,ArchiveRate FROM vwTagGroupTag_REST "
                      "WHERE GroupID=? ORDER BY TagName")
            cursor.execute(strSQL, (groupid,))
            rowTagGroupTags = cursor.fetchall()
            strJSON = []
            for rowTagGroupTag in rowTagGroupTags:
                try:
                    strVal = FormatVal(rowTagGroupTag.Value, rowTagGroupTag.DisplayDigits)
                except Exception:
                    strVal = None
                strJSON.append({
                    'tagid': rowTagGroupTag.TagID,
                    'tagname': rowTagGroupTag.TagName,
                    'tagvalue': strVal,
                    'timestamp': str(rowTagGroupTag.TimeStamp),
                    'engunit': rowTagGroupTag.EngUnit,
                    'archrate': rowTagGroupTag.ArchiveRate
                })
            return Response(json.dumps({'results': strJSON}), mimetype='application/json')
        except Exception:
            return Response(json.dumps({'results': []}), status=500, mimetype='application/json')


class get_tagdetail(Resource):
    @token_required
    def get(self, tagname):
        # Get the Tag's detail
        try:
            cursor = get_db()
            # explicit columns: Tags.SensorName no longer exists, the sensor name
            # comes from DeviceSensor through Tags.SensorID
            strSQL = ("SELECT t.TagID, t.TagName, t.Description, t.DescriptionShort, t.EngUnit, "
                      "t.DataType, t.DataSource, t.SensorID, s.SensorName, t.Zero, t.Span, "
                      "t.Typical, t.DisplayDigits, t.ScanState, t.ArchiveRate, t.LowLowLimit, "
                      "t.LowLimit, t.HighLimit, t.HighHighLimit "
                      "FROM Tags t LEFT JOIN DeviceSensor s ON s.SensorID = t.SensorID "
                      "WHERE t.TagName=?")
            cursor.execute(strSQL, (tagname,))
            rowTag = cursor.fetchone()
            if rowTag is None:
                return Response(
                    json.dumps({'results': {'tagname': "", 'tagvalue': 0,
                                            'engunit': "", 'timestamp': ""}}),
                    mimetype='application/json'
                )
            strJSON = []
            strJSON.append({
                'tagid': rowTag.TagID, 'tagname': rowTag.TagName,
                'desc': rowTag.Description, 'descshort': rowTag.DescriptionShort,
                'engunit': rowTag.EngUnit, 'dataType': rowTag.DataType,
                # 'datasource' replaces 'tagtype' (#98): Tags.TagType is dropped, no client to update
                'datasource': rowTag.DataSource,
                'sensorid': rowTag.SensorID,
                'sensorname': rowTag.SensorName,
                'zero': rowTag.Zero, 'span': rowTag.Span, 'typical': rowTag.Typical,
                'digit': rowTag.DisplayDigits,
                # same answer with SQL Server (bit) and PostgreSQL (smallint)
                'scanstate': None if rowTag.ScanState is None else bool(rowTag.ScanState),
                'scanrate': rowTag.ArchiveRate, 'lowlowlimit': rowTag.LowLowLimit,
                'lowlimit': rowTag.LowLimit, 'highlimit': rowTag.HighLimit,
                'highhighlimit': rowTag.HighHighLimit
            })
            return Response(json.dumps({'results': strJSON}), mimetype='application/json')
        except Exception:
            return Response(
                json.dumps({'results': {'tagname': "", 'tagvalue': 0,
                                        'engunit': "", 'timestamp': ""}}),
                mimetype='application/json'
            )


class get_tagval(Resource):
    @token_required
    def get(self, tagname):
        # Get the Tag's current value and timestamp
        try:
            cursor = get_db()
            strSQL = ("SELECT TagID,TagName,Description,DescriptionShort,Value,"
                      "TimeStamp,EngUnit,DisplayDigits,LowLowLimit,LowLimit,"
                      "HighLimit,HighHighLimit,ArchiveRate "
                      "FROM vwTagSnapShot_Tags WHERE TagName=?")
            cursor.execute(strSQL, (tagname,))
            rowTag = cursor.fetchone()
            if rowTag is None:
                raise ValueError("Tag not found")
            # format the value
            strVal = FormatVal(rowTag.Value, rowTag.DisplayDigits)
            # check tag limits
            if rowTag.LowLimit is not None and rowTag.HighLimit is not None:
                if rowTag.Value < rowTag.LowLowLimit:
                    intLimitCheck = 1
                    dblLimit = FormatVal(rowTag.LowLowLimit, rowTag.DisplayDigits)
                elif rowTag.Value < rowTag.LowLimit:
                    intLimitCheck = 2
                    dblLimit = FormatVal(rowTag.LowLimit, rowTag.DisplayDigits)
                elif rowTag.Value > rowTag.HighHighLimit:
                    intLimitCheck = 3
                    dblLimit = FormatVal(rowTag.HighHighLimit, rowTag.DisplayDigits)
                elif rowTag.Value > rowTag.HighLimit:
                    intLimitCheck = 4
                    dblLimit = FormatVal(rowTag.HighLimit, rowTag.DisplayDigits)
                else:
                    intLimitCheck = 0
                    dblLimit = 0
            else:
                intLimitCheck = -1
                dblLimit = 0

            strJSON = []
            strJSON.append({
                'tagid': rowTag.TagID, 'tagname': rowTag.TagName,
                'description': rowTag.Description,
                'descshort': rowTag.DescriptionShort,
                'tagvalue': strVal, 'engunit': rowTag.EngUnit,
                'timestamp': str(rowTag.TimeStamp),
                'limitcheck': str(intLimitCheck), 'limitval': dblLimit,
                'archrate': str(rowTag.ArchiveRate)
            })
            return Response(json.dumps({'results': strJSON}), mimetype='application/json')
        except Exception:
            return Response(
                json.dumps({'results': {'tagname': "", 'tagvalue': 0,
                                        'engunit': "", 'timestamp': "",
                                        'limitcheck': 0, 'limitval': 0}}),
                mimetype='application/json'
            )


class get_tagval2(Resource):
    @token_required
    def get(self, tagname):
        # Get the Tag's current value and timestamp
        try:
            cursor = get_db()
            strSQL = ("SELECT TagID,TagName,Value,TimeStamp,EngUnit,"
                      "DisplayDigits,LowLowLimit,LowLimit,HighLimit,"
                      "HighHighLimit,ArchiveRate FROM vwTagSnapShot_Tags "
                      "WHERE TagName=?")
            cursor.execute(strSQL, (tagname,))
            rowTag = cursor.fetchone()
            if rowTag is None:
                raise ValueError("Tag not found")
            # format the value
            strVal = FormatVal(rowTag.Value, rowTag.DisplayDigits)
            # check tag limits
            if rowTag.LowLimit is not None and rowTag.HighLimit is not None:
                if rowTag.Value < rowTag.LowLowLimit:
                    intLimitCheck = 1
                    dblLimit = FormatVal(rowTag.LowLowLimit, rowTag.DisplayDigits)
                elif rowTag.Value < rowTag.LowLimit:
                    intLimitCheck = 2
                    dblLimit = FormatVal(rowTag.LowLimit, rowTag.DisplayDigits)
                elif rowTag.Value > rowTag.HighHighLimit:
                    intLimitCheck = 3
                    dblLimit = FormatVal(rowTag.HighHighLimit, rowTag.DisplayDigits)
                elif rowTag.Value > rowTag.HighLimit:
                    intLimitCheck = 4
                    dblLimit = FormatVal(rowTag.HighLimit, rowTag.DisplayDigits)
                else:
                    intLimitCheck = 0
                    dblLimit = 0
            else:
                intLimitCheck = -1
                dblLimit = 0

            strJSON = []
            strJSON.append({
                'tagid': rowTag.TagID, 'tagname': rowTag.TagName,
                'tagvalue': strVal, 'engunit': rowTag.EngUnit,
                'timestamp': str(rowTag.TimeStamp),
                'limitcheck': str(intLimitCheck), 'limitval': dblLimit,
                'archrate': str(rowTag.ArchiveRate)
            })
            return Response(json.dumps({'results': strJSON}), mimetype='application/json')
        except Exception:
            return Response(
                json.dumps({'results': {'tagname': "", 'tagvalue': 0,
                                        'engunit': "", 'timestamp': "",
                                        'limitcheck': 0, 'limitval': 0}}),
                mimetype='application/json'
            )


class get_tagval3(Resource):
    @token_required
    def get(self, tagid):
        # Get the Tag's current value and timestamp
        try:
            cursor = get_db()
            strSQL = ("SELECT TagID,TagName,Value,TimeStamp,EngUnit,"
                      "DisplayDigits,LowLowLimit,LowLimit,HighLimit,"
                      "HighHighLimit,ArchiveRate FROM vwTagSnapShot_Tags "
                      "WHERE TagID=?")
            cursor.execute(strSQL, (tagid,))
            rowTag = cursor.fetchone()
            if rowTag is None:
                raise ValueError("Tag not found")
            # format the value
            strVal = FormatVal(rowTag.Value, rowTag.DisplayDigits)

            strJSON = []
            strJSON.append({
                'tagid': rowTag.TagID, 'tagname': rowTag.TagName,
                'tagvalue': strVal, 'engunit': rowTag.EngUnit,
                'timestamp': str(rowTag.TimeStamp)
            })
            return Response(json.dumps({'results': strJSON}), mimetype='application/json')
        except Exception:
            return Response(
                json.dumps({'results': {'tagname': "", 'tagvalue': 0,
                                        'engunit': "", 'timestamp': ""}}),
                mimetype='application/json'
            )


class get_tagseries(Resource):
    @token_required
    def get(self, tagname, hourspan):
        # Get the Tag's time series values for a time span from now less X hours
        try:
            cursor = get_db()
            intTimespan = int(hourspan) * 3600
            # Use naive local-time datetime for the SQL BETWEEN clause so it
            # matches SQL Server's GetDate() (server local time). We don't use
            # timezone-aware UTC here because the DB column itself is naive.
            dtNowPlusHours = format(
                datetime.now() - timedelta(seconds=intTimespan),
                "%Y-%m-%d %H:%M:%S"
            )
            strSQL = ("SELECT FORMAT(td.TimeStamp,'yyyy-MM-dd HH:mm:ss') AS TimeStamp,"
                      "td.Value AS TagVal FROM TagData td "
                      "INNER JOIN Tags t ON td.TagID=t.TagID "
                      "WHERE t.TagName=? AND td.TimeStamp BETWEEN ? AND GetDate() "
                      "ORDER BY td.TimeStamp")
            cursor.execute(strSQL, (tagname, dtNowPlusHours))
            rowTags = cursor.fetchall()
            if rowTags:
                strJSON = []
                for rowTag in rowTags:
                    strJSON.append({'tagvalue': rowTag.TagVal,
                                    'timestamp': str(rowTag.TimeStamp)})
                return Response(json.dumps({'results': strJSON}), mimetype='application/json')
            else:
                return Response(
                    json.dumps({'results': {'tagvalue': 0,
                                            'timestamp': "1900-01-01 00:00:00"}}),
                    mimetype='application/json'
                )
        except Exception:
            return Response(
                json.dumps({'results': {'tagvalue': 0,
                                        'timestamp': "1900-01-01 00:00:00"}}),
                mimetype='application/json'
            )


class get_tagseries2(Resource):
    @token_required
    def get(self, tagname, startdate, enddate):
        # Get the Tag's time series values for a time range
        try:
            cursor = get_db()
            strSQL = ("SELECT FORMAT(td.TimeStamp,'yyyy-MM-dd HH:mm:ss') AS TimeStamp,"
                      "td.Value AS TagVal FROM TagData td "
                      "INNER JOIN Tags t ON td.TagID=t.TagID "
                      "WHERE t.TagName=? AND td.TimeStamp BETWEEN ? AND ? "
                      "ORDER BY td.TimeStamp")
            cursor.execute(strSQL, (tagname, startdate, enddate))
            rowTags = cursor.fetchall()
            strJSON = []
            if rowTags:
                for rowTag in rowTags:
                    strJSON.append({'tagvalue': rowTag.TagVal,
                                    'timestamp': str(rowTag.TimeStamp)})
                return Response(json.dumps({'results': strJSON}), mimetype='application/json')
            else:
                return Response(
                    json.dumps({'results': {'tagvalue': 0,
                                            'timestamp': "1900-01-01 00:00:00"}}),
                    mimetype='application/json'
                )
        except Exception:
            return Response(
                json.dumps({'results': {'tagvalue': 0,
                                        'timestamp': "1900-01-01 00:00:00"}}),
                mimetype='application/json'
            )


class get_notifchangestatus(Resource):
    @token_required
    def get(self, notifid, status):
        try:
            cursor = get_db()
            cursor.execute(
                "SELECT NotificationID FROM Notification WHERE NotificationID=?",
                (notifid,)
            )
            rowNotif = cursor.fetchone()
            if rowNotif is None:
                return Response(json.dumps({'status': False}), mimetype='application/json')

            cursor.execute(
                "UPDATE Notification SET Active=? WHERE NotificationID=?",
                (status, notifid)
            )
            g.db_cnxn.commit()

            return Response(json.dumps({'status': True}), mimetype='application/json')
        except Exception:
            return Response(json.dumps({'status': False}), mimetype='application/json')


# urls list
# Note: /authenticate/<user>/<pwd>/ is replaced by POST /login (JSON body)
api.add_resource(Login,                 '/login')
api.add_resource(get_tagval,            '/tagvalue/<tagname>/')
api.add_resource(get_tagval2,           '/tagname/<tagname>/')
api.add_resource(get_tagval3,           '/tagvalue2/<tagid>/')
api.add_resource(get_tagseries,         '/tagseries/<tagname>/<hourspan>/')
api.add_resource(get_tagseries2,        '/tagseries2/<tagname>/<startdate>/<enddate>/')
api.add_resource(get_tagdetail,         '/tagdetail/<tagname>/')
api.add_resource(get_taggroup,          '/taggroup/')
api.add_resource(get_taggrouptag,       '/taggrouptag/<groupid>/')
api.add_resource(get_notifchangestatus, '/notifstatus/<notifid>/<status>/')


if __name__ == "__main__":
    # Development mode only. In production, Apache loads this module via
    # mod_wsgi (see REST.wsgi and the uhistorian-ssl.conf Apache vhost).
    # The 'app' object is what mod_wsgi imports and serves.
    app.run(host='127.0.0.1', port=3333, debug=False)
