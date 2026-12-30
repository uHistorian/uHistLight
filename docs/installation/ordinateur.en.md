# Installing on a computer (SQL Server)

This procedure installs uHistorian, SQL Server, the web site and the REST service on one Ubuntu computer, physical or virtual. You will type about ten commands and answer two questions.

## What you need

| Item | Detail |
|---|---|
| Computer | Freshly installed Ubuntu Server 24.04 LTS, 64-bit (x86-64). A virtual machine is fine. |
| Memory and disk | 4 GB of RAM and 20 GB of free disk recommended. The installer refuses to start below 2 GB of RAM or 8 GB of free disk. |
| Account | A normal user with `sudo` rights (not `root`). |
| Network | Internet access to `github.com`, `packages.microsoft.com`, `pypi.org` and the Ubuntu mirrors. |
| Precaution | On a virtual machine, take a snapshot (checkpoint) before you start. |

!!! warning

    SQL Server is installed **on the same computer**; a remote SQL Server is not supported. The **Developer** edition, installed by default, is free but not permitted in production. For a production system, use the `--edition Express` option (free, 10 GB per database) or a paid edition.

## Prepare the computer

The database records timestamps: a wrong clock gives wrong data.

```bash
sudo apt update && sudo apt upgrade -y
sudo timedatectl set-timezone America/Toronto     # your time zone
timedatectl status                                # "System clock synchronized: yes"
```

Restart (`sudo reboot`) if Ubuntu asks for it.

## Install

1.  Copy `uhistorian-VERSION.tar.gz` and `SHA256SUMS` to the computer, then check and extract the archive:

    ```bash
    sha256sum -c SHA256SUMS --ignore-missing      # must display: OK
    tar xzf uhistorian-VERSION.tar.gz
    cd uhistorian-VERSION
    ```

2.  Run the installer:

    ```bash
    sudo ./install.sh
    ```

3.  Answer the questions:

    - the **user name** of the web site administrator;
    - the administrator's **password**, typed twice;
    - optional: a **public host name** (for example a DDNS name), to reach the REST service from outside. Press Enter to skip it.

4.  The installer runs seven steps, one line each, and stops at the first problem: check of the computer, copy of the kit to `/UHist`, SQL Server, database, services, web site and REST service, validation.

All other passwords, the REST service key and the HTTPS certificate are generated automatically and stored under `/etc/uhistorian` and `/etc/ssl/uhistorian`.

## Check the result

At the end, the installer displays a summary with the address of the site. Open `http://<computer address>/` in a browser on the same network and sign in with the administrator you created.

The same checks can be run again at any time, from the kit folder:

```bash
sudo ./install.sh validate                  # database, services, web site, REST service and secrets
sudo systemctl status 'uh*'                 # state of the uHistorian services
sudo systemctl status apache2 mssql-server  # web server and database
```

## Where things are

| Location | Content |
|---|---|
| `/UHist/BIN`, `/UHist/WEB`, `/UHist/ETC` | The programs |
| `/UHist/DATA`, `/UHist/LOG` | Data, backups and logs |
| `/etc/uhistorian` | Passwords and keys. **Never copy them into an email or a support ticket.** |
| `/etc/ssl/uhistorian` | HTTPS certificate `uhistorian.crt` and its private key. Only the `.crt` file is ever copied elsewhere. |

## If something goes wrong

| Symptom | What to do |
|---|---|
| The installer stopped | Fix the cause shown, then run `sudo ./install.sh` again. Details: `/var/log/uhistorian-install.log` (option `--verbose` shows everything on screen). |
| A first attempt created the database and then failed | If you are certain it holds nothing to keep: `sudo ./install.sh --reset-db` (asks you to type `DELETE`). |
| The site shows "Internal Server Error" | `sudo tail -40 /var/log/apache2/error.log` |
| A service does not start | `sudo journalctl -u <service name> -n 50`. SQL Server must start first. |

!!! info

    The web site uses HTTP (port 80): keep the computer on a trusted network. The REST service of the iPhone application uses HTTPS (port 443) with a self-signed certificate, see [Dataview on iPhone](../manuel-d-utilisation/visualisation/dataview-sur-iphone.md).
