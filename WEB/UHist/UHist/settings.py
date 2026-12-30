#################################################################################
#
#  	Django settings for UHist project.
#
#  	Title:  	settings.py
#  	By:     	P.Brisson
#  	Date:   	October 11, 2016
#
#  	Modified by     Date		Comments
#   P. Brisson      20MAR2020   Add API key
#   M. Daigle       14MAR2024   Change Database settings
#   M. Daigle       20NOV2026   Upgrade to Django 5.2
#   M. Daigle       21NOV2026   Use the secret key file
#   R. Ouellet      27NOV2026   Change a few files locations
#   M. Daigle       26DEC2026   PostgreSQL as an alternative (UHIST_DB_ENGINE)
#   M. Daigle       27DEC2026   Cookies sent over HTTPS only (UHIST_HTTPS=1)
#
##################################################################################

import os
import pyodbc
pyodbc.pooling = False

# Build paths inside the project like this: os.path.join(BASE_DIR, ...)
BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEFAULT_AUTO_FIELD = 'django.db.models.AutoField'
SILENCED_SYSTEM_CHECKS = ['models.E028']


# ---------------------------------------------------------------------------
# Secrets: nothing sensitive is stored in this file.
# Each secret is read from the environment (UHIST_<NAME>) or from a file in
# SECRETS_DIR (owner root, group uhsecrets, mode 640 — Documentation/Deployment/Secrets.md):
#   each component in its own subdirectory: SQL login passwords in SECRETS_DIR/sql/<login>
#   (uhdb_web), the other secrets of the web site in SECRETS_DIR/web/<name>.
# Never place these files in the repository (.gitignore).
# ---------------------------------------------------------------------------
SECRETS_DIR = os.environ.get('UHIST_SECRETS_DIR', '/etc/uhistorian')

def read_secret(name, subdir=''):
    """Return a secret from the environment (UHIST_<NAME>) or from SECRETS_DIR/[subdir/]<name>."""
    env_value = os.environ.get('UHIST_' + name.upper())
    if env_value:
        return env_value
    path = os.path.join(SECRETS_DIR, subdir, name)
    try:
        with open(path, encoding='utf-8') as f:
            return f.read().strip()
    except FileNotFoundError:
        raise RuntimeError("Secret '%s' not found (environment or %s)" % (name, path))
    except PermissionError:
        raise RuntimeError("No permission to read %s (expected root:uhsecrets, mode 640; the account running Django must be a member of uhsecrets)" % path)


# SECURITY WARNING: keep the secret key used in production secret!
SECRET_KEY = read_secret('django_secret_key', 'web')    # /etc/uhistorian/web/django_secret_key

# SECURITY WARNING: don't run with debug turned on in production!
DEBUG = False

# Names / addresses the clients type to reach the server. Default: the test servers.
# Production: set UHIST_ALLOWED_HOSTS (comma-separated) in /etc/apache2/envvars.
ALLOWED_HOSTS = [h.strip() for h in os.environ.get(
    'UHIST_ALLOWED_HOSTS',
    'localhost,127.0.0.1,uhist-srv01,192.168.1.205,uhist-4000,192.168.1.209').split(',') if h.strip()]

# Application definition

INSTALLED_APPS = [
    'tools',
    'scadmin',
    'devices',
    'tags',
    'taggroups',
    'notifications',
    'parameters',
    'messagelogs',
    'dataview',
    'eventviewer',
    'django.contrib.admin',
    'django.contrib.auth',
    'django.contrib.contenttypes',
    'django.contrib.sessions',
    'django.contrib.messages',
    'django.contrib.staticfiles',
]

MIDDLEWARE = [
    'django.middleware.security.SecurityMiddleware',
    'django.contrib.sessions.middleware.SessionMiddleware',
    'django.middleware.common.CommonMiddleware',
    'django.middleware.csrf.CsrfViewMiddleware',
    'django.contrib.auth.middleware.AuthenticationMiddleware',
    # Must stay right after AuthenticationMiddleware (needs request.user):
    # identifies the Django user on the SQL Server session (SESSION_CONTEXT)
    'UHist.middleware.SqlSessionUserMiddleware',
    # Activates the language of the user (profile), else the language cookie, else LANGUAGE_CODE
    'UHist.middleware.UserLanguageMiddleware',
    'django.contrib.messages.middleware.MessageMiddleware',
    'django.middleware.clickjacking.XFrameOptionsMiddleware',
]

ROOT_URLCONF = 'UHist.urls'

TEMPLATES = [
    {
        'BACKEND': 'django.template.backends.django.DjangoTemplates',
        'DIRS': [],
        'APP_DIRS': True,
        'OPTIONS': {
            'context_processors': [
                'django.template.context_processors.debug',
                'django.template.context_processors.request',
                'django.contrib.auth.context_processors.auth',
                'django.contrib.messages.context_processors.messages',
            ],
        },
    },
]

WSGI_APPLICATION = 'UHist.wsgi.application'


# Database
# https://docs.djangoproject.com/en/5.2/ref/settings/#databases

# UHIST_DB_ENGINE: sqlserver (default) or postgresql (Raspberry Pi prototype)
if os.environ.get('UHIST_DB_ENGINE', 'sqlserver').lower() == 'postgresql':
    DATABASES = {
        'default': {
            'ENGINE': 'UHist.pgbackend',
            'NAME': os.environ.get('UHIST_DB_NAME', 'uhist'),
            'USER': 'uhdb_web',
            'PASSWORD': read_secret('uhdb_web', 'pgsql'),    # /etc/uhistorian/pgsql/uhdb_web
            'HOST': os.environ.get('UHIST_DB_SERVER', 'localhost'),
            'PORT': os.environ.get('UHIST_DB_PORT', '5432'),
            'AUTOCOMMIT': True,
        }
    }
else:
    DATABASES = {
        'default': {
            'ENGINE': 'mssql',
            'NAME': 'UHIST',
            'USER': 'uhdb_web',
            'PASSWORD': read_secret('uhdb_web', 'sql'),    # /etc/uhistorian/sql/uhdb_web
            'HOST': 'localhost',
            'PORT': '1433',
            'AUTOCOMMIT': True,
            'OPTIONS': {
                'driver': 'ODBC Driver 18 for SQL Server',
                'extra_params': 'TrustServerCertificate=yes',
            },
        }
    }


# Password validation
# https://docs.djangoproject.com/en/5.2/ref/settings/#auth-password-validators

AUTH_PASSWORD_VALIDATORS = [
    {
        'NAME': 'django.contrib.auth.password_validation.UserAttributeSimilarityValidator',
    },
    {
        'NAME': 'django.contrib.auth.password_validation.MinimumLengthValidator',
    },
    {
        'NAME': 'django.contrib.auth.password_validation.CommonPasswordValidator',
    },
    {
        'NAME': 'django.contrib.auth.password_validation.NumericPasswordValidator',
    },
]


# Internationalization
# https://docs.djangoproject.com/en/5.2/topics/i18n/

LANGUAGE_CODE = 'fr'

# Languages the user can choose (the choice is saved in SCUser.Language)
LANGUAGES = [
    ('fr', 'Français'),
    ('en', 'English'),
]

TIME_ZONE = 'America/Toronto'

USE_I18N = True

# Naive datetimes in local time, consistent with the existing database
USE_TZ = False

LOCALE_PATHS = [os.path.join(os.path.dirname(__file__), "locale")]

# Static files (CSS, JavaScript, Images)
# https://docs.djangoproject.com/en/5.2/howto/static-files/

STATIC_URL = '/assets/'
STATIC_ROOT = '/var/www/uhistorian/assets'
STATICFILES_DIRS = [os.path.join(BASE_DIR, 'assets')]

LOGIN_URL = 'uhist'
LOGIN_REDIRECT_URL = 'uhist'

AUTH_USER_MODEL = 'scadmin.SCUser'

# --- To enable once the site is served over HTTPS (they break the login over plain HTTP) ---
# CSRF_TRUSTED_ORIGINS = ['https://your-server-name']
# SESSION_COOKIE_SECURE = True
# CSRF_COOKIE_SECURE = True
# UHIST_HTTPS=1 does it (Raspberry Pi, apache.sh)
if os.environ.get('UHIST_HTTPS') == '1':
    SESSION_COOKIE_SECURE = True
    CSRF_COOKIE_SECURE = True

# Send unhandled-exception tracebacks (500 errors) to Apache's error.log
LOGGING = {
    'version': 1,
    'disable_existing_loggers': False,
    'handlers': {'console': {'class': 'logging.StreamHandler'}},
    'loggers': {'django.request': {'handlers': ['console'], 'level': 'ERROR'}},
}
