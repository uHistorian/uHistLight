# uHistorian REST service: deployment

The REST service (`REST.py`) is what the **DataView iPhone app** talks to. It is a Flask application served
by Apache (`mod_wsgi`) over **HTTPS** on port 443. It has no service of its own: when Apache runs, REST runs.

On a new computer, `install.sh` (stage 6) deploys it for you. This page explains what it does, where the
files are, and how to check, renew or repair it.

## 1. How it works

- The app signs in with `POST /login` and a JSON body `{"username": "...", "password": "..."}`. The accounts
  are the **web site accounts** (table `scadmin_scuser`): create a user on the web site, use it on the phone.
- The answer holds a **JWT token**, valid 8 hours, sent afterwards in the header
  `Authorization: Bearer <token>`. The app does not keep the password.
- The service reads the database with the SQL login `uhdb_rest` (read access).

| Route | Purpose |
|---|---|
| `POST /login` | Sign in, returns the token |
| `/taggroup/`, `/taggrouptag/<groupid>/` | Tag groups and their tags |
| `/tagvalue/<tagname>/`, `/tagname/<tagname>/`, `/tagvalue2/<tagid>/` | Current value of a tag |
| `/tagseries/<tagname>/<hours>/`, `/tagseries2/<tagname>/<start>/<end>/` | History of a tag |
| `/tagdetail/<tagname>/` | Definition of a tag |
| `/notifstatus/<id>/<status>/` | Enable or disable a notification |

## 2. Where things are

| What | Where |
|---|---|
| Code | `/UHist/WEB/FLASK/REST/REST.py`, `REST.wsgi` |
| Python environment | `/UHist/WEB/venv` (shared with the Django site) |
| Library used by `REST.py` | `/UHist/BIN/Lib/UHistLib.py` |
| Apache virtual host | `/etc/apache2/sites-available/uhistorian-ssl.conf` (written by `deploy_rest.sh`) |
| JWT signing key | `/etc/uhistorian/rest/jwt_secret` (`root:uhsecrets`, 640) |
| SQL password of `uhdb_rest` | `/etc/uhistorian/sql/uhdb_rest` (`root:uhsecrets`, 640) |
| Certificate (public) | `/etc/ssl/uhistorian/uhistorian.crt` (644): the file copied to the iPhone |
| Certificate (private key) | `/etc/ssl/uhistorian/uhistorian.key` (600): never leaves the computer |
| Logs | `/var/log/apache2/uhrest_error.log`, `uhrest_access.log`; deployment: `/var/log/uhistorian-rest-deploy.log` |

The account that runs the service, `www-data`, is a member of the group `uhsecrets`, which is how it reads
the two secret files. Apache must be **restarted** (not reloaded) after that group change.

## 3. Deployment

Prerequisites: the database, `deploy_uhist.sh` and `deploy_uhistorian_web.sh` are done (`install.sh` does
everything in order).

```bash
sudo /UHist/ETC/Install/uhist-web-deploy/deploy_rest.sh --dry-run     # shows what would be done
sudo /UHist/ETC/Install/uhist-web-deploy/deploy_rest.sh
```

| Option | Meaning |
|---|---|
| `--server-name NAME` | Name of the server (default: short host name). It must be in the certificate. |
| `--alt VALUE` | Extra name or address in the certificate (DDNS name, public IP). Can be repeated. |
| `--regen-cert` | Replace the certificate (see section 4) |
| `--reset-jwt` | Generate a new signing key: every phone has to sign in again |
| `--skip-apt`, `--skip-firewall` | Do not install packages / do not open port 443 in UFW |
| `--dry-run` | Change nothing, print what would be done |

The script is safe to run again: an existing certificate and key are kept. It does, in order:

1. installs Apache, `mod_wsgi` and `openssl` if needed, and enables the Apache modules `ssl`, `headers`, `wsgi`;
2. creates the certificate with `generate_cert.sh` (kept if it already exists);
3. creates the JWT key, straight into its file, never displayed (kept if it already exists);
4. makes sure `www-data` reads the two secret files and `UHistLib` (an ACL is added only if needed);
5. writes and enables the virtual host, checks the configuration and restarts Apache;
6. opens port 443 if the UFW firewall is active;
7. **tests** the service: it sends a login for an unknown user to `https://localhost/login` and expects
   **HTTP 401**. That answer proves that the certificate, Apache, the key and the database all work
   (a 500 means a database or secret problem).

## 4. The certificate and the iPhone

The certificate is **self-signed**, valid 10 years. It lists the host name, `localhost`, every IP address
of the computer, and the names given with `--alt`. The app must use one of these names or addresses.

```bash
openssl x509 -in /etc/ssl/uhistorian/uhistorian.crt -noout -subject -enddate -ext subjectAltName
openssl x509 -in /etc/ssl/uhistorian/uhistorian.crt -noout -fingerprint -sha256
```

- **Install on the phone**: copy `uhistorian.crt` to the iPhone, install the profile, then enable it under
  *Settings > General > About > Certificate Trust Settings*. See the DataView developer guide (section 4).
- **If the IP address of the computer changes**, the certificate no longer matches. Replace it, restart
  Apache (the script does it) and install the new file again on every phone:

  ```bash
  sudo /UHist/ETC/Install/uhist-web-deploy/deploy_rest.sh --regen-cert
  ```

  The old certificate is kept next to the new one (`uhistorian.crt.old.<date>`).
- **A dynamic public IP** is better handled with a DDNS name added at the start (`--alt name.example.net`).
- **App Store review** needs a certificate trusted without any installation (for example Let's Encrypt), on a
  server reachable from the Internet. A self-signed certificate is for your own phones.

## 5. Manual equivalent

What `deploy_rest.sh` does can be done by hand, for understanding or repair:

```bash
sudo a2enmod ssl headers wsgi
sudo /UHist/ETC/Install/uhist-web-deploy/generate_cert.sh --host $(hostname -s)
sudo install -d -o root -g uhsecrets -m 750 /etc/uhistorian/rest
python3 -c "import secrets,sys; sys.stdout.write(secrets.token_urlsafe(64))" | sudo tee /etc/uhistorian/rest/jwt_secret >/dev/null
sudo chown root:uhsecrets /etc/uhistorian/rest/jwt_secret && sudo chmod 640 /etc/uhistorian/rest/jwt_secret
sudo usermod -aG uhsecrets www-data
# virtual host: copy /etc/apache2/sites-available/uhistorian-ssl.conf from a working installation, then:
sudo a2ensite uhistorian-ssl && sudo apache2ctl configtest && sudo systemctl restart apache2
```

## 6. Testing from a computer

```bash
read -rp "User: " U; read -rsp "Password: " PW; echo
printf '{"username":"%s","password":"%s"}' "$U" "$PW" | \
  curl -s --cacert /etc/ssl/uhistorian/uhistorian.crt https://<server name or address>/login \
       -H 'Content-Type: application/json' -d @-
```

The answer holds `token` and `expires_in` (28800 seconds). Then:

```bash
curl -s --cacert /etc/ssl/uhistorian/uhistorian.crt -H "Authorization: Bearer <token>" https://<server>/taggroup/
```

Never type a password directly in a command line (it stays in the shell history).

## 7. Security notes

- The JWT key and the SQL passwords are never displayed, e-mailed or put in a ticket. Whoever has the JWT
  key can forge sign-in tokens: if it is exposed, run `deploy_rest.sh --reset-jwt`.
- Port 443 should be reachable from your own network only. To use the app from outside, a VPN is safer
  than forwarding the port on the router.
- The HSTS header is off on purpose (see the virtual host): turn it on only when every client has installed the certificate.

## 8. Troubleshooting

| Symptom | Cause and fix |
|---|---|
| HTTP 500 on `/login` | `sudo tail -40 /var/log/apache2/uhrest_error.log`. Usual causes: password of `uhdb_rest` wrong or unreadable, `UHistLib` not readable by `www-data`, table `scadmin_scuser` missing. |
| `No permission to read .../jwt_secret` in the error log | `www-data` is not in group `uhsecrets`, or the file is not `root:uhsecrets` 640. Fix, then **restart** Apache. |
| No answer on port 443 | `sudo apache2ctl -S` and `sudo ss -ltnp \| grep :443`. Another site (`default-ssl`) may hold the port: `sudo a2dissite default-ssl`. |
| HTTP 401 for a good user | The user must exist and be active on the web site; the password is the web site password. |
| The iPhone says "Secure connection failed" | The certificate is not trusted on the phone (install it, enable it under Certificate Trust Settings) or the address used by the app is not in the certificate. |
| Apache warns `AH01909` | The name in the virtual host is not a name of the certificate. Run `deploy_rest.sh --server-name <a name of the certificate>`. |
