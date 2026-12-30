#!/usr/bin/env bash
# deploy_uhist.sh - Deploy the Python 3.12 venv and the systemd services of uHistorian.
#
# Usage:
#   sudo ./deploy_uhist.sh [options]
#
# Options:
#   --dry-run     Show what would be done (and print the unit files), change nothing
#   --no-start    Enable the services but do not (re)start them
#   --skip-apt    Do not install system packages (python3.12, build tools, unixODBC)
#   -h, --help    Show this help
#
# Environment overrides (all optional):
#   UH_BASE_DIR   Application root           (default: /UHist/BIN)
#   UH_VENV_DIR   Virtual environment path   (default: $UH_BASE_DIR/venv)
#   UH_REQ_FILE   Requirements file          (default: /UHist/ETC/Install/uhist-deploy/requirements.lock)
#   UH_ROOT_DIR   Tree owned by the service user (default: /UHist)
#   UH_EXCLUDE_DIRS
#                 Trees left untouched (default: /UHist/WEB, the Django site)
#   UH_SERVICE_PASS
#                 Optional password for the uhservice account. By default the
#                 account is created with a locked password (nobody logs in as
#                 uhservice; use "sudo -iu uhservice" to work as that user).
#   UH_SECRET_BASE
#                 Secrets directory (default: /etc/uhistorian)
#
# The services run as the "uhservice" user (except WatchDog and PCInfo, which
# stay root). The script creates the user if needed, gives it ownership of
# /UHist and adds it to the "uhsecrets" group.
#
# Secret files (least privilege): in /etc/uhistorian/sql only the passwords the
# services and the REST API need are readable by group uhsecrets
# (uhdb_web, uhdb_rest, uhdb_service: root:uhsecrets 640). The administration
# password (uhdb_admin) stays root:root 600 and is never readable by the web user.
#
# Services created (one per application):
#   uhcalc, uhnotif, uhtotalizer, uhwatchdog, uhpcinfo
# The OpenWeather and MQTT interfaces are NOT created here: one unit per
# instance (uhopenweather<ID>, uhmqtt<ID>) is created from the Parameters page
# by uhist-iface-service (see ETC/Install/SystemFiles/install_systemfiles.sh).
#
# Modified by     Date         Comments
# M. Daigle       23DEC2026    uhdb_admin kept root:root 600; locked service
#                              account (no prompt); uhopenweather unit removed
#                              (instances are managed by uhist-iface-service).
# M. Daigle       24DEC2026    DATA/SQLBackup (owned by mssql) is left alone.
#
# The SQL Server connection (wait/retry) is handled by the uHistorian library,
# not by systemd.

set -euo pipefail

BASE_DIR="${UH_BASE_DIR:-/UHist/BIN}"
VENV_DIR="${UH_VENV_DIR:-$BASE_DIR/venv}"
REQ_FILE="${UH_REQ_FILE:-/UHist/ETC/Install/uhist-deploy/requirements.lock}"
UNIT_DIR="/etc/systemd/system"
PYTHON_BIN="python3.12"
SERVICE_USER="uhservice"
ROOT_DIR="${UH_ROOT_DIR:-/UHist}"
SECRET_BASE="${UH_SECRET_BASE:-/etc/uhistorian}"
SECRET_GROUP="uhsecrets"
# SQL secrets read through group uhsecrets: the site (uhdb_web), the REST API
# (uhdb_rest) and the services (uhdb_service).
# Any other file in sql/ (uhdb_admin, ...) is left alone.
SQL_SECRETS_GROUP_READ="${UH_SQL_SECRETS_GROUP_READ:-uhdb_web uhdb_rest uhdb_service}"
# Space-separated trees that this script must never chown/chmod.
EXCLUDE_DIRS="${UH_EXCLUDE_DIRS:-$ROOT_DIR/WEB $ROOT_DIR/DATA/SQLBackup}"

# unit name | script (relative to BASE_DIR) | description | grab tty1 (yes/no) | run as
# Only uhcalc takes the console, as in the original uhcalc.service: several
# services cannot all own tty1 at the same time.
# WatchDog and PCInfo keep running as root (system-level access).
SERVICES=(
  "uhcalc|Main/Calc.py|uH Calc Service|yes|$SERVICE_USER"
  "uhnotif|Main/Notif.py|uH Notif Service|no|$SERVICE_USER"
  "uhtotalizer|Main/Totalizer.py|uH Totalizer Service|no|$SERVICE_USER"
  "uhwatchdog|Main/WatchDog.py|uH Watchdog Service|no|root"
  "uhpcinfo|Interface/PCInfo/PCInfo.py|uH PCInfo Service|no|root"
)

DRY=0
START=1
APT=1

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run)  DRY=1 ;;
    --no-start) START=0 ;;
    --skip-apt) APT=0 ;;
    -h|--help)  sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done

log()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mWARN:\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

# Run a command, or only print it in dry-run mode.
run() {
  if (( DRY )); then echo "[dry-run] $*"; else "$@"; fi
}

if (( ! DRY && EUID != 0 )); then
  die "Run as root (sudo ./deploy_uhist.sh)."
fi

# ---------------------------------------------------------------------------
# 1. System packages
# ---------------------------------------------------------------------------
if (( APT )); then
  log "Installing system packages"
  run apt-get update -qq
  # build-essential/-dev/unixodbc-dev: needed to compile netifaces, pyodbc, ...
  run apt-get install -y python3.12 python3.12-venv python3.12-dev \
      build-essential unixodbc-dev
fi

if (( ! DRY )); then
  command -v "$PYTHON_BIN" >/dev/null \
    || die "$PYTHON_BIN not found (Ubuntu 24.04 ships it; older releases need the deadsnakes PPA)."
fi

# ---------------------------------------------------------------------------
# 2. Service account
# ---------------------------------------------------------------------------
log "Service account: $SERVICE_USER"
if id "$SERVICE_USER" >/dev/null 2>&1; then
  echo "User $SERVICE_USER already exists, password unchanged."
elif (( DRY )); then
  echo "[dry-run] useradd -m -s /bin/bash $SERVICE_USER (locked password)"
else
  # No password: the account cannot log in, the services run through systemd.
  useradd -m -s /bin/bash "$SERVICE_USER"
  if [[ -n "${UH_SERVICE_PASS:-}" ]]; then
    printf '%s:%s\n' "$SERVICE_USER" "$UH_SERVICE_PASS" | chpasswd
    unset UH_SERVICE_PASS
  fi
fi
# Serial ports (pyserial): the service must be able to open /dev/ttyUSB*, /dev/ttyS*
if getent group dialout >/dev/null; then
  run usermod -aG dialout "$SERVICE_USER"
fi

# ---------------------------------------------------------------------------
# 3. Virtual environment
# ---------------------------------------------------------------------------
log "Virtual environment: $VENV_DIR"
if (( ! DRY )) && [[ ! -f "$REQ_FILE" ]]; then
  die "Requirements file not found: $REQ_FILE"
fi

if [[ -x "$VENV_DIR/bin/python" ]]; then
  if (( ! DRY )) && ! "$VENV_DIR/bin/python" -c 'import sys; sys.exit(sys.version_info[:2] != (3, 12))'; then
    die "$VENV_DIR exists but is not Python 3.12. Remove it and run again."
  fi
  echo "Existing venv kept."
else
  run mkdir -p "$(dirname "$VENV_DIR")"
  run "$PYTHON_BIN" -m venv "$VENV_DIR"
fi

run "$VENV_DIR/bin/python" -m pip install --upgrade pip
run "$VENV_DIR/bin/python" -m pip install -r "$REQ_FILE"

# pyodbc needs a SQL Server ODBC driver; it is not installed by this script.
if command -v odbcinst >/dev/null && ! odbcinst -q -d 2>/dev/null | grep -qi 'ODBC Driver'; then
  warn "No 'ODBC Driver xx for SQL Server' found (msodbcsql18 from Microsoft's repository)."
fi

# ---------------------------------------------------------------------------
# 4. Permissions
# ---------------------------------------------------------------------------
log "Permissions"
# Whole application tree (scripts, venv, data): owned by the service account.
# Directories in EXCLUDE_DIRS (the Django site, owned by www-data) are skipped,
# and so is $ROOT_DIR itself (only its content is changed).
PRUNE=()
for d in $EXCLUDE_DIRS; do
  PRUNE+=( -path "$d" -prune -o )
done
run find "$ROOT_DIR" -mindepth 1 "${PRUNE[@]}" -exec chown "$SERVICE_USER:$SERVICE_USER" {} +
run find "$ROOT_DIR" -mindepth 1 "${PRUNE[@]}" -exec chmod u+rwX,g+rX {} +
if (( ! DRY )) && ! runuser -u "$SERVICE_USER" -- test -x "$ROOT_DIR"; then
  warn "$SERVICE_USER cannot enter $ROOT_DIR (needs execute permission on it)."
fi
# Shell scripts must be executable (python scripts run through the interpreter).
if (( DRY )); then
  echo "[dry-run] chmod u+x on *.sh files under $ROOT_DIR"
else
  find "$ROOT_DIR" -path "$VENV_DIR" -prune -o -type f -name '*.sh' -exec chmod u+x {} +
fi

# Secrets under /etc/uhistorian: the service account joins group "uhsecrets".
if ! getent group "$SECRET_GROUP" >/dev/null; then
  run groupadd --system "$SECRET_GROUP"
fi
run usermod -aG "$SECRET_GROUP" "$SERVICE_USER"

if [[ -d "$SECRET_BASE/sql" ]]; then
  # The directory must be traversable by the group (the web user, member of
  # uhsecrets, reads uhdb_rest through it) but listing/reading is per file.
  run chgrp "$SECRET_GROUP" "$SECRET_BASE/sql"
  run chmod 750 "$SECRET_BASE/sql"
  for name in $SQL_SECRETS_GROUP_READ; do
    f="$SECRET_BASE/sql/$name"
    if [[ -f "$f" ]]; then
      run chown "root:$SECRET_GROUP" "$f"
      run chmod 640 "$f"
    else
      warn "$f not found (skipped)."
    fi
  done
  # Anything else in sql/ (uhdb_admin...) must not be readable by the group.
  if (( ! DRY )); then
    while IFS= read -r -d '' f; do
      base="$(basename "$f")"
      case " $SQL_SECRETS_GROUP_READ " in *" $base "*) continue ;; esac
      if [[ "$(stat -c %a "$f")" != "600" || "$(stat -c %U:%G "$f")" != "root:root" ]]; then
        warn "$f is not root:root 600 (administration secret): fixing."
        chown root:root "$f"; chmod 600 "$f"
      fi
    done < <(find "$SECRET_BASE/sql" -maxdepth 1 -type f -print0)
  fi
else
  warn "$SECRET_BASE/sql not found: no SQL secret to fix."
fi

# The service account must read its own SQL password.
if (( ! DRY )) && [[ -f "$SECRET_BASE/sql/uhdb_service" ]]; then
  runuser -u "$SERVICE_USER" -- test -r "$SECRET_BASE/sql/uhdb_service" \
    || warn "$SERVICE_USER cannot read $SECRET_BASE/sql/uhdb_service (expected root:$SECRET_GROUP, mode 640)."
fi

# ---------------------------------------------------------------------------
# 5. systemd units
# ---------------------------------------------------------------------------
# Print the unit file for one service.
render_unit() {
  local desc="$1" script="$2" tty="$3" user="$4"
  local conflicts="" tty_lines=""
  if [[ "$tty" == yes ]]; then
    conflicts=$'Conflicts=getty@tty1.service\n'
    tty_lines=$'StandardInput=tty-force\n'
  fi
  cat <<EOF
[Unit]
Description=$desc
After=network-online.target mssql-server.service
Wants=network-online.target mssql-server.service
${conflicts}StartLimitIntervalSec=300
StartLimitBurst=10

[Service]
Type=simple
User=$user
Environment=PYTHONUNBUFFERED=1
ExecStart=$VENV_DIR/bin/python3 $BASE_DIR/$script
${tty_lines}Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF
}

log "Creating systemd units in $UNIT_DIR"
INSTALLED=()
for entry in "${SERVICES[@]}"; do
  IFS='|' read -r unit script desc tty user <<<"$entry"
  if [[ ! -f "$BASE_DIR/$script" ]]; then
    warn "$BASE_DIR/$script not found: $unit.service skipped."
    continue
  fi
  content="$(render_unit "$desc" "$script" "$tty" "$user")"
  target="$UNIT_DIR/$unit.service"

  if (( DRY )); then
    echo "[dry-run] write $target"
    echo "------------------------------------------------------------"
    echo "$content"
    echo "------------------------------------------------------------"
  else
    if [[ -f "$target" ]] && ! diff -q <(echo "$content") "$target" >/dev/null; then
      cp -n "$target" "$target.bak" 2>/dev/null || true   # keep the first backup only
      echo "$target updated (previous version saved as $target.bak)"
    fi
    echo "$content" > "$target"
    chmod 644 "$target"
  fi
  INSTALLED+=("$unit.service")
done

(( ${#INSTALLED[@]} )) || die "No service installed (no application script found under $BASE_DIR)."

run systemctl daemon-reload
run systemctl enable "${INSTALLED[@]}"
if (( START )); then
  log "(Re)starting services"
  run systemctl restart "${INSTALLED[@]}"
fi

# ---------------------------------------------------------------------------
# 6. Summary
# ---------------------------------------------------------------------------
if (( ! DRY )); then
  log "Status"
  for u in "${INSTALLED[@]}"; do
    printf '  %-26s enabled=%-9s active=%s\n' "$u" \
      "$(systemctl is-enabled "$u" 2>/dev/null || true)" \
      "$(systemctl is-active "$u" 2>/dev/null || true)"
  done
fi
log "Done."
