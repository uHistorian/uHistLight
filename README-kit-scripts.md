# Installation kit: the scripts (for maintainers)

Users read `INSTALL.md`. Last change: 26DEC2026.

Files (same layout as the repository, under ETC/Install):

| File | What changed |
|---|---|
| `uhist-deploy/deploy_uhist.sh` | `uhdb_admin` stays root:root 600; only `uhdb_web`, `uhdb_rest`, `uhdb_service` are readable by group `uhsecrets`; `sql/` is 750 root:uhsecrets; the `uhservice` account has a locked password (no prompt; `UH_SERVICE_PASS` still accepted); the `uhopenweather` unit is no longer created (instances are managed by `uhist-iface-service`) |
| `uhist-web-deploy/generate_cert.sh` | Moved here from `WEB/FLASK/REST/` (`git mv`). No manual edit: host name and IPs are detected, `--alt` adds names; keeps an existing certificate unless `--force`; old one saved as `.old.<date>`; runs as root without `sudo` |
| `uhist-web-deploy/deploy_rest.sh` | New: Apache modules, certificate, JWT key, access of `www-data`, HTTPS vhost, firewall, `/login` probe (expects HTTP 401) |
| `install.sh` (root) and `ETC/Install/install.sh` | New: the installer. 7 stages (pre-check, copy to /UHist, SQL Server, database, services, web + REST, validation), state file `/var/lib/uhistorian/install.state`, log `/var/log/uhistorian-install.log`, `--dry-run`, `--verbose`, `--yes`, `--reset-db`. Generates every password (never printed), asks only for the web administrator |
| `ETC/Install/01-check.sh` | New: pre-check, changes nothing (Ubuntu 24.04, memory, disk, clock, ports 80/443/1433, Internet access) |
| `ETC/Install/06-validate.sh` | New: validation (SQL accounts, job, secrets permissions, services, web, REST/HTTPS, certificate); `--start` starts the system |
| `ETC/Install/lib/common.sh` | New: shared helpers (log, state, password generator) |
| `ETC/Install/lib/mssql.sh` | Safe restart of SQL Server: waits for the end of the start, forces a stop that hangs |
| `ETC/Install/lib/progress.sh` | One line per stage on the screen, the details in the log |
| `ETC/Install/release/` | `build-release.sh` (builds the archive to publish) and `scan_secrets.py`; not included in the release |
| `SystemFiles/install_systemfiles.sh` | New: installs `uhist-iface-service` (/usr/local/sbin), the sudoers rule (checked with `visudo`), `uhist-services.list` and the `*.service.in` models (/etc/uhistorian/services) |

On a new machine everything is started by one command: `sudo ./install.sh` (it runs, in order: SQL Server,
database deployment, `deploy_uhist.sh`, `deploy_uhistorian_web.sh`, `install_systemfiles.sh`, `deploy_rest.sh`, `06-validate.sh`).

To try on the test VM:

    sudo ./install.sh --dry-run          # lists the stages and runs only the pre-check
    sudo ETC/Install/uhist-web-deploy/deploy_rest.sh --dry-run
    sudo ETC/Install/SystemFiles/install_systemfiles.sh --dry-run
    sudo ETC/Install/uhist-deploy/deploy_uhist.sh --dry-run --skip-apt

