#################################################################################
#
#   UHistorian REST WSGI entry point
#
#   Title:      REST.wsgi
#   By:         M.Daigle
#
#   Modified by     Date        Comments
#   M. Daigle       03MAY2026   Removed hardcoded secret_key. JWT secret is now
#                               loaded inside REST.py from /etc/uhistorian/rest/jwt_secret.
#                               Path corrected to match real deployment.
#   M. Daigle       25NOV2026   Validated for Ubuntu 24.04 / Python 3.12.
#                               No code changes required (no datetime or
#                               ODBC usage here).
#
#################################################################################
import logging
import sys

logging.basicConfig(stream=sys.stderr)

# Path to the directory containing REST.py (must match the real deployment).
sys.path.insert(0, '/UHist/WEB/FLASK/REST/')

# Apache/mod_wsgi imports the Flask app object as 'application'.
# The JWT secret is loaded inside REST.py from /etc/uhistorian/rest/jwt_secret.
from REST import app as application
