# Django Deployment Guide — Virtual Environment from `Django-req.txt`

Target: **uHistorian Web** (Django 5.2 LTS) on **Ubuntu 24.04 LTS**, Python 3.12, Apache 2.4 + mod_wsgi (daemon mode), SQL Server via ODBC Driver 18.

Conventions used in this guide:

| Item | Value |
|---|---|
| Project directory | `/UHist/WEB/UHist` (contains `manage.py`) |
| Django module | `UHist` (`UHist/settings.py`, `UHist/wsgi.py`) |
| Virtual environment | `/UHist/WEB/venv` |
| Requirements file | `/UHist/WEB/UHist/Django-req.txt` |
| Static files | `/var/www/uhistorian/static` |
| Secrets directory | `/etc/uhistorian` (`sql/`, `web/`; group `uhsecrets`) |
| Apache site | `uhistorian` |

---

## 1. Overview

```
Browser → Apache 2.4 → mod_wsgi (daemon "uhistorian") → Django → mssql-django → pyodbc → unixODBC → ODBC Driver 18 → SQL Server
```

The Python packages (Django, mssql-django, pyodbc, …) live in the virtual environment and are installed from `Django-req.txt`. The system packages (Python itself, unixODBC, the Microsoft ODBC driver, Apache, mod_wsgi) are installed with `apt`.

**Key rule:** the Python used to create the virtual environment must be the **same minor version** that mod_wsgi was built against. On Ubuntu 24.04, `libapache2-mod-wsgi-py3` is built for the system Python 3.12, so create the venv with `/usr/bin/python3.12`.

---

## 2. System prerequisites (Ubuntu 24.04)

```bash
sudo apt update
sudo apt install -y \
    python3.12 python3.12-venv python3.12-dev python3-pip \
    build-essential unixodbc unixodbc-dev \
    apache2 apache2-dev libapache2-mod-wsgi-py3 \
    curl gnupg
```

Notes:

- `python3.12-venv` is required: without it, `python3 -m venv` fails with *"ensurepip is not available"*.
- `build-essential`, `python3.12-dev` and `unixodbc-dev` are only needed if a package has to be compiled. `pyodbc` normally installs from a prebuilt wheel, but keep them as a fallback.

### 2.1 Microsoft ODBC Driver 18

If `msodbcsql18` is not already installed:

```bash
curl -fsSL https://packages.microsoft.com/keys/microsoft.asc \
  | sudo gpg --dearmor -o /usr/share/keyrings/microsoft-prod.gpg

curl -fsSL https://packages.microsoft.com/config/ubuntu/24.04/prod.list \
  | sudo tee /etc/apt/sources.list.d/mssql-release.list

# Make sure the list points to the keyring above
sudo sed -i 's#^deb \[#deb [signed-by=/usr/share/keyrings/microsoft-prod.gpg #' \
  /etc/apt/sources.list.d/mssql-release.list 2>/dev/null || true

sudo apt update
sudo ACCEPT_EULA=Y apt install -y msodbcsql18
```

Verify:

```bash
odbcinst -q -d          # must list [ODBC Driver 18 for SQL Server]
```

---

## 3. Get the project code

Copy the project to `/UHist/WEB/UHist` (ZIP, `rsync`, git — any method) so that this file exists:

```
/UHist/WEB/UHist/manage.py
```

```bash
sudo mkdir -p /UHist/WEB
# example with rsync from another machine:
# sudo rsync -a user@source:/path/UHist/ /UHist/WEB/UHist/
```

---

## 4. The requirements file `Django-req.txt`

### 4.1 Creating it (once, on a machine where the application already works)

From the **working** virtual environment:

```bash
source /path/to/working/venv/bin/activate
pip freeze > Django-req.txt
```

Then **clean the file by hand** before using it on Ubuntu:

- Remove Windows-only packages (`pywin32`, `pypiwin32`, `waitress` if only used on Windows, `colorama` pulled by Windows tools, etc.).
- Remove editable installs (`-e ...`) and local paths (`file:///...`).
- Remove development-only tools (debuggers, test runners, linters) unless you want them in production.
- Keep exact versions (`==`) so that every deployment is reproducible.

### 4.2 Recommended content

The exact list depends on what the project imports. A typical uHistorian web requirements file looks like this — **replace the versions with the ones from your own `pip freeze`**:

```text
# Django-req.txt — uHistorian Web (Django 5.2 LTS, Python 3.12)
Django==5.2.*
mssql-django==1.6
pyodbc==5.2.0
django-datatables-view==1.20.0

# Transitive dependencies are installed automatically.
# Use a full `pip freeze` output instead if you need a byte-for-byte rebuild.
```

Two styles are possible; pick one:

| Style | What it contains | When to use |
|---|---|---|
| **Direct only** (above) | Only the packages the project imports | Easier to maintain, allows security patches of sub-dependencies |
| **Full freeze** | Every package with `==` pin | Exact, reproducible rebuild of a validated environment |

Store `Django-req.txt` with the project (`/UHist/WEB/UHist/Django-req.txt`) and keep it under version control.

---

## 5. Create the virtual environment

```bash
cd /UHist/WEB

# 1. Create the venv with the system Python 3.12
sudo /usr/bin/python3.12 -m venv /UHist/WEB/venv

# 2. Upgrade the packaging tools inside the venv
sudo /UHist/WEB/venv/bin/pip install --upgrade pip setuptools wheel

# 3. Install the packages from the requirements file
sudo /UHist/WEB/venv/bin/pip install -r /UHist/WEB/UHist/Django-req.txt
```

> You do **not** need to `source venv/bin/activate` — calling `/UHist/WEB/venv/bin/pip` and `/UHist/WEB/venv/bin/python` directly always uses the right environment. This is also how Apache will use it (see section 8).

### 5.1 Verify the installation

```bash
/UHist/WEB/venv/bin/pip check                       # "No broken requirements found."
/UHist/WEB/venv/bin/pip list                        # compare with Django-req.txt
/UHist/WEB/venv/bin/python -c "import django, pyodbc; print(django.get_version(), pyodbc.version)"
/UHist/WEB/venv/bin/python -c "import pyodbc; print(pyodbc.drivers())"
```

The last command must include `'ODBC Driver 18 for SQL Server'`.

### 5.2 Troubleshooting `pip install`

| Symptom | Cause / fix |
|---|---|
| `ensurepip is not available` | `sudo apt install python3.12-venv` |
| `error: command 'gcc' failed` / `Python.h: No such file` | `sudo apt install build-essential python3.12-dev` |
| `fatal error: sql.h: No such file` (while building pyodbc) | `sudo apt install unixodbc-dev` |
| `No matching distribution found` | Version pinned in the file does not exist for Python 3.12, or a Windows-only package is still listed — edit `Django-req.txt` |
| `ERROR: pip's dependency resolver ... conflicts` | Two pinned packages are incompatible; relax one pin, run `pip check` |
| `externally-managed-environment` | You ran the *system* `pip`. Always use `/UHist/WEB/venv/bin/pip` |

### 5.3 Server without Internet access (optional)

On a machine with Internet access and the **same** OS/Python version:

```bash
python3.12 -m venv /tmp/dl && /tmp/dl/bin/pip install --upgrade pip
/tmp/dl/bin/pip download -r Django-req.txt -d wheelhouse/
```

Copy the `wheelhouse/` folder and `Django-req.txt` to the server, then:

```bash
sudo /UHist/WEB/venv/bin/pip install --no-index --find-links=/path/to/wheelhouse \
     -r /UHist/WEB/UHist/Django-req.txt
```

---

## 6. Django configuration

### 6.1 Secrets

`settings.py` reads each secret with `read_secret(name, subdir)`: environment variable `UHIST_<NAME>` first, otherwise the file `SECRETS_DIR/<subdir>/<name>` (`SECRETS_DIR` = `/etc/uhistorian`, overridable with `UHIST_SECRETS_DIR`).

| Secret | File | Owner / mode |
|---|---|---|
| SQL password of the `uhdb_web` login | `/etc/uhistorian/sql/uhdb_web` | `root:uhsecrets` 640 |
| Django `SECRET_KEY` | `/etc/uhistorian/web/django_secret_key` | `root:uhsecrets` 640 |

The account running Django (`www-data`) must be a member of the group `uhsecrets`, and every parent directory must be traversable by that group. The other files in `/etc/uhistorian/sql/` (admin, REST, runtime passwords) stay `root:root` 600.

```bash
# Group and membership (Apache must be RESTARTED afterwards to pick up the new group)
getent group uhsecrets || sudo groupadd --system uhsecrets
sudo usermod -aG uhsecrets www-data

# Directories
sudo install -d -o root -g uhsecrets -m 750 /etc/uhistorian/web
sudo chgrp uhsecrets /etc/uhistorian /etc/uhistorian/sql
sudo chmod g+x /etc/uhistorian /etc/uhistorian/sql

# SQL password (never put it on a command line)
sudo install -o root -g uhsecrets -m 640 /etc/uhistorian/sql/uhdb_web_pwd /etc/uhistorian/sql/uhdb_web

# Django SECRET_KEY
sudo sh -c '/UHist/WEB/venv/bin/python -c "from django.core.management.utils import get_random_secret_key as g; print(g(), end=\"\")" > /etc/uhistorian/web/django_secret_key'
sudo chown root:uhsecrets /etc/uhistorian/web/django_secret_key && sudo chmod 640 /etc/uhistorian/web/django_secret_key

# Check
sudo -u www-data cat /etc/uhistorian/sql/uhdb_web >/dev/null && echo "readable"
```

`deploy_uhistorian_web.sh` performs all of this automatically.

### 6.2 Settings to review for the server

- `ALLOWED_HOSTS` — read from `UHIST_ALLOWED_HOSTS` (comma-separated), set in `/etc/apache2/envvars` for Apache, e.g. `export UHIST_ALLOWED_HOSTS='uhist-svr01,192.168.1.209,localhost,127.0.0.1'` (the deployment script does this).
- `DEBUG = False`.
- `STATIC_ROOT` / `STATIC_URL` — the directory `collectstatic` writes to and the URL prefix. The Apache `Alias` in section 8 must use the same two values (e.g. `STATIC_URL = '/assets/'` → `Alias /assets/ <STATIC_ROOT>/`). The deployment script reads them from `settings.py`. The directory must be writable by `www-data`.
- `DATABASES['default']` — `ENGINE: 'mssql'`, `NAME: 'UHIST'`, `HOST`/`PORT`, `OPTIONS: {'driver': 'ODBC Driver 18 for SQL Server', 'extra_params': 'TrustServerCertificate=yes'}`.

### 6.3 Check, static files, migrations

```bash
cd /UHist/WEB/UHist

# Configuration check (as the web user so that secrets are read like in production)
sudo -u www-data /UHist/WEB/venv/bin/python manage.py check --deploy

# Collect static files
sudo install -d -o www-data -g www-data -m 755 <STATIC_ROOT>      # value from settings.py
sudo -u www-data /UHist/WEB/venv/bin/python manage.py collectstatic --noinput

# Migration status (read-only)
sudo -u www-data /UHist/WEB/venv/bin/python manage.py showmigrations
```

> **Do not run `manage.py migrate` with the `uhdb_web` login.** That login only has `db_datareader`, `db_datawriter` and `EXECUTE` rights and cannot create or alter tables. If migrations must be applied (for example after upgrading from Django 2.1), take a database backup first and run `migrate` with a temporary privileged login.

### 6.4 Quick test with the Django development server

```bash
cd /UHist/WEB/UHist
sudo -u www-data /UHist/WEB/venv/bin/python manage.py runserver 0.0.0.0:8000
# open http://<server>:8000/ then stop with Ctrl+C
```

This is only a smoke test; production uses Apache.

---

## 7. File permissions

Apache runs as `www-data`. It needs read access to the code and the venv.

```bash
sudo chown -R root:www-data /UHist/WEB
sudo find /UHist/WEB -type d -exec chmod 750 {} +
sudo find /UHist/WEB -type f -exec chmod 640 {} +
sudo chmod 750 /UHist/WEB/venv/bin/*          # keep executables runnable
```

`/UHist` and `/UHist/WEB` must also be traversable (`x`) by `www-data`.

---

## 8. Apache + mod_wsgi (daemon mode)

```bash
sudo a2enmod wsgi
sudo a2dissite 000-default
```

Create `/etc/apache2/sites-available/uhistorian.conf`:

```apache
<VirtualHost *:80>
    ServerName uhist-2998-1
    ServerAlias 192.168.1.208

    ErrorLog  ${APACHE_LOG_DIR}/uhistorian_error.log
    CustomLog ${APACHE_LOG_DIR}/uhistorian_access.log combined

    # --- Django application ---------------------------------------------
    # python-home  -> the virtual environment created from Django-req.txt
    # python-path  -> the folder that contains the "UHist" package
    WSGIDaemonProcess uhistorian \
        python-home=/UHist/WEB/venv \
        python-path=/UHist/WEB/UHist \
        processes=2 threads=15 \
        display-name=%{GROUP}
    WSGIProcessGroup uhistorian
    WSGIApplicationGroup %{GLOBAL}
    WSGIScriptAlias / /UHist/WEB/UHist/UHist/wsgi.py

    <Directory /UHist/WEB/UHist/UHist>
        <Files wsgi.py>
            Require all granted
        </Files>
    </Directory>

    # --- Static files (served directly by Apache) -----------------------
    Alias /static/ /var/www/uhistorian/static/
    <Directory /var/www/uhistorian/static>
        Require all granted
    </Directory>
</VirtualHost>
```

Enable and start:

```bash
sudo apache2ctl configtest            # must print "Syntax OK"
sudo a2ensite uhistorian
sudo systemctl reload apache2
```

Why these options:

- `python-home` points mod_wsgi to the venv. This is what makes the packages installed from `Django-req.txt` available to Django under Apache.
- `WSGIApplicationGroup %{GLOBAL}` runs the app in the main Python interpreter, which avoids problems with C extensions such as `pyodbc`.
- Daemon mode lets you reload the code without restarting Apache (see section 9).

---

## 9. Day-to-day operations

### Reload code and templates after a change

With `DEBUG = False`, Django caches templates and Python modules are loaded once. To reload:

```bash
sudo touch /UHist/WEB/UHist/UHist/wsgi.py
```

### After changing static files

```bash
cd /UHist/WEB/UHist
sudo -u www-data /UHist/WEB/venv/bin/python manage.py collectstatic --noinput
```

### Add or upgrade a package

```bash
sudo /UHist/WEB/venv/bin/pip install "package==X.Y.Z"
sudo /UHist/WEB/venv/bin/pip check
# then update Django-req.txt (add/edit the line, or regenerate with pip freeze and clean it)
sudo touch /UHist/WEB/UHist/UHist/wsgi.py
```

### Rebuild the virtual environment from scratch

Do this after an OS upgrade, a Python minor-version change, or if the venv is damaged:

```bash
sudo mv /UHist/WEB/venv /UHist/WEB/venv.old
sudo /usr/bin/python3.12 -m venv /UHist/WEB/venv
sudo /UHist/WEB/venv/bin/pip install --upgrade pip setuptools wheel
sudo /UHist/WEB/venv/bin/pip install -r /UHist/WEB/UHist/Django-req.txt
sudo chown -R root:www-data /UHist/WEB/venv
sudo systemctl reload apache2
# when everything works: sudo rm -rf /UHist/WEB/venv.old
```

> A virtual environment is **not relocatable**: never copy `venv/` from another machine or another path. Always recreate it from `Django-req.txt`.

---

## 10. Verification checklist

```bash
# 1. Packages
/UHist/WEB/venv/bin/pip check

# 2. ODBC driver visible to Python
/UHist/WEB/venv/bin/python -c "import pyodbc; print(pyodbc.drivers())"

# 3. Django can reach SQL Server (run as the web user)
cd /UHist/WEB/UHist
sudo -u www-data /UHist/WEB/venv/bin/python manage.py shell -c \
  "from django.db import connection; c=connection.cursor(); c.execute('SELECT DB_NAME(), SUSER_SNAME()'); print(c.fetchone())"
# expected: ('UHIST', 'uhdb_web')

# 4. mod_wsgi is loaded and matches Python 3.12
apache2ctl -M | grep wsgi
apt list --installed 2>/dev/null | grep mod-wsgi

# 5. Site answers
curl -I http://localhost/
```

---

## 11. Troubleshooting

| Symptom | Likely cause and fix |
|---|---|
| **500** and `ModuleNotFoundError: No module named 'django'` in the Apache log | `python-home` is missing/wrong in `WSGIDaemonProcess`, or the venv is not readable by `www-data` (section 7) |
| `ModuleNotFoundError: No module named 'UHist'` | `python-path` does not point to `/UHist/WEB/UHist` |
| `ImportError: ... undefined symbol` / `Fatal Python error` at startup | Python version of the venv differs from the one mod_wsgi was built for. Recreate the venv with `/usr/bin/python3.12` |
| `Can't open lib 'ODBC Driver 18 for SQL Server'` | `msodbcsql18` not installed, or the name in `settings.py` does not match `odbcinst -q -d` |
| `Login failed for user 'uhdb_web'` | Wrong password in `/etc/uhistorian/sql/uhdb_web`, or SQL login disabled |
| `The EXECUTE permission was denied on the object '...'` | Missing `GRANT EXECUTE` on that stored procedure for `uhdb_web` |
| `SSL Provider: certificate verify failed` | Keep `TrustServerCertificate=yes` in `extra_params`, or install a trusted certificate on SQL Server |
| `DisallowedHost` / HTTP 400 | Add the host name/IP used in the browser to `UHIST_ALLOWED_HOSTS` in `/etc/apache2/envvars`, then `sudo systemctl restart apache2` |
| `No permission to read /etc/uhistorian/...` | `www-data` is not in group `uhsecrets`, the file is not `root:uhsecrets` 640, or a parent directory is not traversable. Restart Apache after adding the group |
| Pages unstyled / 404 on `/static/...` | Run `collectstatic`; check the `Alias /static/` block and the permissions of `/var/www/uhistorian/static` |
| Code or template change not visible | `sudo touch /UHist/WEB/UHist/UHist/wsgi.py` |
| No traceback in the log | Look in `/var/log/apache2/uhistorian_error.log` (the site's own log, not `error.log`) |

Useful log commands:

```bash
sudo tail -n 50 /var/log/apache2/uhistorian_error.log
sudo tail -f    /var/log/apache2/uhistorian_access.log
```

---

## 12. Quick reference — full sequence

```bash
# System
sudo apt update
sudo apt install -y python3.12 python3.12-venv python3.12-dev python3-pip build-essential \
    unixodbc unixodbc-dev apache2 apache2-dev libapache2-mod-wsgi-py3
# (install msodbcsql18 — section 2.1)

# Code → /UHist/WEB/UHist  (section 3)

# Virtual environment
sudo /usr/bin/python3.12 -m venv /UHist/WEB/venv
sudo /UHist/WEB/venv/bin/pip install --upgrade pip setuptools wheel
sudo /UHist/WEB/venv/bin/pip install -r /UHist/WEB/UHist/Django-req.txt
/UHist/WEB/venv/bin/pip check

# Secrets (section 6.1), permissions (section 7)

# Django
cd /UHist/WEB/UHist
sudo -u www-data /UHist/WEB/venv/bin/python manage.py check --deploy
sudo -u www-data /UHist/WEB/venv/bin/python manage.py collectstatic --noinput

# Apache (section 8)
sudo a2enmod wsgi && sudo a2ensite uhistorian && sudo a2dissite 000-default
sudo apache2ctl configtest && sudo systemctl reload apache2
```
