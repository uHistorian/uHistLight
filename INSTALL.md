# Installing uHistorian

Step-by-step guide to install and update uHistorian on an Ubuntu computer (virtual machine or physical).
You do not need to be an IT professional: you will type about ten commands and answer two questions.

> Tested on 26 December 2026: complete installation on a new Ubuntu Server 24.04 virtual machine (4 GB of RAM),
> without any manual step, then the web site and the DataView iPhone app.

---

## 1. What you need

| Item | Detail |
|---|---|
| Computer | Ubuntu Server 24.04 LTS, freshly installed, 64-bit (x86-64). A virtual machine is fine. |
| Memory and disk | 4 GB of RAM and 20 GB of free disk space are advised. The installer refuses to start below 2 GB of RAM or 8 GB of free disk. Your data needs more disk space over time. |
| Account | A normal user with `sudo` rights (not `root`). |
| Network | Internet access to `github.com`, `packages.microsoft.com`, `pypi.org` and the Ubuntu mirrors. |
| Safety net | On a virtual machine, take a **snapshot / checkpoint** before you start. |

This kit installs SQL Server **on the same computer**. It does not support a remote SQL Server.

---

## 2. Step 1: Prepare the computer

Update Ubuntu, set the time zone, and check that the clock is synchronised. The database stores timestamps, so a wrong clock gives wrong data.

```bash
sudo apt update && sudo apt upgrade -y
sudo timedatectl set-timezone America/Toronto     # use your own time zone
timedatectl status                                # "System clock synchronized: yes"
```

Restart if Ubuntu asks you to: `sudo reboot`.

---

## 3. Step 2: Download the kit

Open the **Releases** page of the project on GitHub and note the latest version number (for example `1.0`).
Then, in the terminal:

```bash
VERSION=1.0
cd ~
sudo apt install -y wget
wget https://github.com/uHistorian/uHistLight/releases/download/v$VERSION/uhistorian-$VERSION.tar.gz
wget https://github.com/uHistorian/uHistLight/releases/download/v$VERSION/SHA256SUMS
sha256sum -c SHA256SUMS --ignore-missing          # must print: OK
tar xzf uhistorian-$VERSION.tar.gz
cd uhistorian-$VERSION
```

If `sha256sum` does not print `OK`, the download is damaged: delete the files and download them again.

---

## 4. Step 3: Run the installer

```bash
sudo ./install.sh
```

The installer runs seven stages in order, one line for each, and stops at the first problem. It takes about
5 minutes with a fast Internet connection (3 minutes on our test machine):

```
  [ OK ] 1/7  Pre-check of the computer        9 s
  [ OK ] 2/7  Copy of the kit to /UHist        1 s
  [ .. ] 3/7  SQL Server 2025                  48 s  Installing mssql-server
```

The details go to `/var/log/uhistorian-install.log`. To see them on the screen, add `--verbose`.

| Stage | What happens | Script |
|---|---|---|
| 1 | **Pre-check**: Ubuntu version, memory, disk space, clock, free ports 80, 443 and 1433, access to GitHub, Microsoft, PyPI and Ubuntu. Nothing is changed. | `01-check.sh` |
| 2 | The kit is **copied to `/UHist`** | `install.sh` |
| 3 | **SQL Server** 2025: Microsoft repository, command-line tools, SQL Server Agent. The password of the `sa` account is generated and saved in `/etc/uhistorian/sys/sa`. | `install-sqlserver-2025.sh` |
| 4 | **Database UHIST**: database, four SQL accounts, tables, procedures, triggers, base data, nightly backup job. The passwords are generated and saved in `/etc/uhistorian`. | `uhist-db-deploy/deploy.sh` |
| 5 | **Services**: Python environment (`venv`), the `uh*` services, file permissions | `uhist-deploy/deploy_uhist.sh` |
| 6 | **Web site and REST service**: Apache, Django, static files, first web administrator, helper files of the Parameters page, REST service key and HTTPS certificate | `uhist-web-deploy/deploy_uhistorian_web.sh`, `SystemFiles/install_systemfiles.sh`, `uhist-web-deploy/deploy_rest.sh` |
| 7 | **Validation and start**: tests every part, starts the system in the right order | `06-validate.sh` |

### What the installer asks you

Two things:

1. The **user name** of the web site administrator.
2. The **password** of that administrator (typed twice).

And one optional question: a **public host name** (for example a free DDNS name), if you want to reach the REST service from outside your network. Press Enter to skip it.

Everything else is detected or generated, including all SQL Server passwords, the REST service key and the certificate. The passwords are saved under `/etc/uhistorian` (readable by the system only) and are never displayed.

### If something goes wrong

Read the message: the screen shows the cause, or the last lines of the log.
Fix the problem, then continue where the installer stopped:

```bash
sudo ./install.sh
```

If a first attempt created the database `UHIST` and then failed, the installer refuses to go on, to protect your data. When you are sure the database holds nothing worth keeping, delete it and start again:

```bash
sudo ./install.sh --reset-db       # asks you to type DELETE to confirm
```

Ctrl-C stops the installer safely: the same command continues later. When you ask for help, send the file
`/var/log/uhistorian-install.log`: the installer does not write any password in it.

---

## 5. Step 4: Check the result

At the end, the installer prints a summary (all green) with the address of the site.
Open it in a web browser, from any computer on the same network:

```
http://<address of the Ubuntu computer>/
```

Log in with the administrator you created in Step 3.
You can run the same checks again at any time:

```bash
sudo ./install.sh validate         # tests SQL Server, the services, the web site, the REST service and the secrets
```

Useful commands:

```bash
sudo systemctl status 'uh*'                 # state of the uHistorian services
sudo systemctl status apache2 mssql-server  # web server and database
```

### Where things are

| Location | Content |
|---|---|
| `/UHist/BIN`, `/UHist/WEB`, `/UHist/ETC` | Programs (do not edit them on a customer system) |
| `/UHist/DATA`, `/UHist/LOG` | Your data, backups and logs |
| `/etc/uhistorian` | Passwords and keys: SQL accounts, the SQL Server administrator (`sys/sa`) and the REST service key (`rest/jwt_secret`). Readable only by the system. **Never copy them into an e-mail or a ticket.** |
| `/etc/ssl/uhistorian` | The HTTPS certificate `uhistorian.crt` and its private key `uhistorian.key`. Copy only the `.crt` file; the key never leaves the computer. |

To read a generated password (for example to connect with a database tool):

```bash
sudo cat /etc/uhistorian/sql/uhdb_admin; echo
```

### The REST service and the iPhone app

The REST service used by the DataView app on the iPhone is served by Apache over **HTTPS** (port 443).
The installer creates a **self-signed certificate** for this computer: it covers the computer's name and
its IP address, plus the public host name if you gave one. Nothing has to be edited by hand.

- The deployment steps, the files involved and the checks are described in `ETC/Install/uhist-web-deploy/REST-Deployment.md`.
- The file to copy to the iPhone is `/etc/ssl/uhistorian/uhistorian.crt`. Section 4 of that
  document explains how to install and trust it. Each installation has its own certificate: an iPhone can hold several.
- If the IP address of the computer changes, the certificate no longer matches. Regenerate it with
  `sudo /UHist/ETC/Install/uhist-web-deploy/deploy_rest.sh --regen-cert`, then install it again on every iPhone.
- To use the app from outside your network, forward port 443 of your router to this computer and use a
  DDNS host name. Exposing the service to the Internet is a risk: a VPN is safer.

---

## 6. Updating uHistorian

The update keeps your data, passwords, certificate and settings. uHistorian stops for a few minutes, and no data is
collected during that time. On a virtual machine, take a **snapshot / checkpoint** first.

Download the new `uhistorian-VERSION.tar.gz` and `SHA256SUMS` in the same folder (as in Step 2), then check what the
update would do. This changes nothing:

```bash
sudo uh-update uhistorian-VERSION.tar.gz --check
```

Then update:

```bash
sudo uh-update uhistorian-VERSION.tar.gz
```

If the command `uh-update` does not exist yet (system installed with an early test kit), extract the new archive and
run the script it contains:

```bash
tar xzf uhistorian-VERSION.tar.gz
sudo ./uhistorian-VERSION/update.sh
```

The update makes a safety copy of the database and of the programs, installs the new version, applies the database
changes, then checks that everything that worked before still works. **If something fails, the previous version is put
back automatically.** The copies of the last two updates are kept in `/var/backups/uhistorian-update` (programs) and
`/UHist/DATA/SQLBackup` (database). Log: `/var/log/uhistorian-update.log`.

### On a Raspberry Pi

The commands are the same. Differences:

- The update works on the folder where uHistorian was installed (it reads it from the services); the backup of the
  database and of the programs are together in `/var/backups/uhistorian-update`.
- The check after the update looks at the services, the web site, the REST API and the database. It also waits for a new
  value to be stored and shows a warning if none arrives.
- To check the services: `sudo bash <uHistorian folder>/ETC/Install/uhist-db-deploy-pg/services.sh status`.
- Do not switch the Pi off during the update. A power cut is the one case where the previous version is not put back
  by itself.

---

## 7. Troubleshooting

| Symptom | What to do |
|---|---|
| The pre-check reports a missing resource | Add the memory or disk it names, then `sudo ./install.sh`. |
| `wget` cannot reach GitHub | Check the network, proxy and DNS of the computer. |
| The installer stopped half-way | `sudo ./install.sh`. Read `/var/log/uhistorian-install.log`. |
| The web site shows "Internal Server Error" | Look at the last lines of `/var/log/apache2/error.log` (`sudo tail -40 ...`). |
| A service does not start | `sudo journalctl -u <service name> -n 50`. SQL Server must be running first. |
| The iPhone app reports a certificate error | Check that the certificate on the phone is the current one (copied after the last renewal) and that the IP address or host name used by the app is in it: `openssl x509 -in /etc/ssl/uhistorian/uhistorian.crt -noout -ext subjectAltName`. |
| You forgot the web administrator password | `sudo -u www-data /UHist/WEB/venv/bin/python /UHist/WEB/UHist/manage.py changepassword <user name>` |

---

## 8. Good to know

- The Django web site uses plain **HTTP** (port 80). Keep the computer on a trusted network. The REST service uses **HTTPS** with a self-signed certificate (see Step 4).
- The installer is for **new installations** only. To update an existing system, see section 6.
- The installer installs SQL Server **Developer** edition by default: it is free but not licensed for production use. For a production system use `sudo ./install.sh --edition Express` (free, production allowed, 10 GB per database) or a paid edition.
- The installer refuses to run on a computer that already has uHistorian, SQL Server data or the secret files, so that it never overwrites an existing system.

---

## Appendix: publishing a release (maintainers)

1. Commit everything, then check and build:

   ```bash
   ./ETC/Install/release/build-release.sh --check      # checks only
   ./ETC/Install/release/build-release.sh 1.0          # creates the two files in ~/uhistorian-releases/1.0
   ```

   The build uses the last commit, leaves out the development files, and stops if it finds a possible secret, a
   missing file, a script that is not executable or no `LICENSE`.
2. Install that archive on a clean virtual machine (restore the checkpoint first). It must finish without any manual step.
3. On GitHub: **Releases > Draft a new release**, tag `v1.0`, attach `uhistorian-1.0.tar.gz` and `SHA256SUMS`, publish.

If the public repository is not a new one, scan its **whole Git history** for secrets first (`gitleaks`, `trufflehog`).
A password found in the history must be changed, even if the file was deleted since.
