# Installing on a Raspberry Pi (PostgreSQL)

This procedure installs uHistorian, the PostgreSQL database, the web site, the REST service and, if you wish, an MQTT broker and the nightly backup on a Raspberry Pi.

## What you need

| Item | Detail |
|---|---|
| Computer | Raspberry Pi 4 or 5 |
| System | Ubuntu Server 24.04 LTS, 64-bit |
| Storage | At least 4 GB free. A USB SSD is better than an SD card. |
| Backup | Optional: a USB key, which will be **erased** |
| Account | Your Ubuntu account, with `sudo` rights |

## Install

1.  Copy `uhistorian-VERSION.tar.gz` to the Pi, into your home folder.

2.  Extract it and run the installer, **without `sudo`**:

    ```bash
    tar xzf uhistorian-VERSION.tar.gz
    bash uhistorian-VERSION/install_pi.sh
    ```

3.  Answer the questions, all asked at the beginning:

    1.  the time zone;
    2.  the backup: the USB key to prepare and the encryption passphrase (12 characters or more);
    3.  the name and password (8 characters or more) of the web site administrator;
    4.  the installation of the Mosquitto MQTT broker and the password of the `uh_mosquito` account used by the sensors;
    5.  another name for the Pi (for example for a VPN), or Enter.

4.  Confirm. The installation takes 10 to 30 minutes; details go to `~/uhist-install.log`.

!!! warning

    Keep the backup passphrase somewhere else (password manager). Without it, the copies on the USB key are lost.

!!! warning

    The extracted folder **becomes the installation**: do not delete or rename it.

If a step fails, fix the cause and run the same command again: what is already done is kept.

## Check the result

At the end, the installer displays the address of the site, `https://<Pi address>/`. Because the certificate is self-signed, the browser shows a warning on the first visit. The public certificate is `/etc/ssl/uhistorian/uhistorian.crt`.

To check the services:

```bash
sudo bash ~/uhistorian-VERSION/ETC/Install/uhist-db-deploy-pg/services.sh status
```

The state of the services is also shown on the site, on the [Settings](../manuel-d-utilisation/configuration/parametres-generaux.md) page, section **Services uHistorian**.

## Replace a Raspberry Pi

Plug the backup USB key into the new Pi before running `install_pi.sh`: the installer offers to restore the newest copy. The OpenWeather key and the Telegram and Pushover tokens are not part of the copies; they must be entered again. See [Backup and restore](../manuel-d-utilisation/maintenance/sauvegarde-et-restauration.md).
