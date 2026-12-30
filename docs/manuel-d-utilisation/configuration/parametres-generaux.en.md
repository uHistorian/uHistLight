# General settings

The **Settings** page gathers the settings of the uHistorian server. The menu on the left gives access to the sections:

| Section | Purpose |
|---|---|
| [Site](#site) | Customer details |
| [Email](#email) | Mail server |
| [WatchDog](#watchdog) | Monitoring of devices and tags |
| [Contacts](#contacts) | Recipients of alerts |
| [Digital State](#digital-state) | State lists of digital tags |
| [Interface Open Weather](../interfaces/openweather.md) | Weather data |
| [Interface MQTT](../interfaces/mqtt.md) | MQTT sensors |
| [Services uHistorian](#services-uhistorian) | State and control of the services |

!!! info

    Always click the diskette to save your changes.

## Site

![Site](../../assets-en/parametres-generaux/param-site.png){ width=900 }

Customer name, contact, phone and email. The **Tag prefix** (5 characters at most) identifies the site in tag names. The maximum numbers of tags and devices are shown for information.

## Email

![Email](../../assets-en/parametres-generaux/param-email.png){ width=900 }

| Field | Description |
|---|---|
| From | Sender address. Use a real address: some servers reject others. |
| SMTP server | Server that relays the emails |
| SMTP port | 465, 587 or 25 |
| SMTP user | Account on the mail server |
| SMTP password | Password of that account (or application password) |

## WatchDog

The WatchDog monitors active devices and tags, and warns the contacts who receive error messages.

![WatchDog](../../assets-en/parametres-generaux/param-watchdog.png){ width=900 }

| Field | Description |
|---|---|
| Object prefix, Object | Subject of the messages |
| Message | Email text |
| SMS Topic | Text of the phone alert |
| Execution frequency | Monitoring period, in minutes |
| Validate devices | Monitor communication with devices |
| Validate tags | Report tags whose value is no longer updated |

A single message groups all faulty devices and tags, at most once per period. Tags without a source (*NotAssigned*) are not monitored.

## Contacts

The recipients of [notifications](notifications-et-gestion-des-evenements.md) and error messages.

![Contacts](../../assets-en/parametres-generaux/param-contact.png){ width=900 }

1.  Click **+** to create a contact, or choose one in the list;
2.  Enter the name;
3.  **Email**: leave empty if the contact does not want emails;
4.  **Texto** and text provider: see below; leave empty if no phone alert is wanted;
5.  Check **Send error messages** for WatchDog alerts;
6.  Save. The trash can deletes the contact.

### Telegram and Pushover

| Provider | Content of the Texto field |
|---|---|
| Telegram | The *chat id* of the person or group (a number), or `@channel_name`. The person must first open the bot in Telegram and press **Start**. |
| Pushover | The person's Pushover user key |

The administrator must also save once, on the server, the Telegram bot token (`/etc/uhistorian/telegram/bot_token`) or the Pushover application token (`/etc/uhistorian/pushover/app_token`). The token is never in the database. For Telegram:

**Raspberry Pi**:

```bash
sudo install -d -m 750 /etc/uhistorian/telegram
read -rsp "Token: " T; echo
printf '%s' "$T" | sudo tee /etc/uhistorian/telegram/bot_token >/dev/null; unset T
sudo chmod 600 /etc/uhistorian/telegram/bot_token
sudo bash <uHistorian folder>/ETC/Install/uhist-db-deploy-pg/services.sh install
```

**Computer (SQL Server)**:

```bash
sudo install -d -m 750 -o root -g uhsecrets /etc/uhistorian/telegram
read -rsp "Token: " T; echo
printf '%s' "$T" | sudo tee /etc/uhistorian/telegram/bot_token >/dev/null; unset T
sudo chgrp uhsecrets /etc/uhistorian/telegram/bot_token
sudo chmod 640 /etc/uhistorian/telegram/bot_token
sudo systemctl restart uhnotif uhwatchdog
```

For Pushover, use the `pushover` folder and the `app_token` file.

## Digital State

A *Digital Set* gives a label to each value of a digital tag (for example 0 = Closed, 1 = Open).

![Digital Set](../../assets-en/parametres-generaux/param-digital-set.png){ width=900 }

1.  Click **+**, or choose an existing set;
2.  Enter the name, then the values and their states (**+** adds a line, **X** removes it);
3.  Save.

The tags that use the set are listed below the states. The **System** set is protected.

## Services uHistorian

![Services](../../assets-en/parametres-generaux/param-services-uhistorian.png){ width=900 }

This section shows the state of each service, whether it starts automatically and the times of its last start and stop. The buttons, in order, **start**, **restart**, **stop** or **disable** a service. The list is refreshed every 15 seconds.

!!! warning

    A stopped service no longer collects, calculates or alerts. A disabled service does not restart with the machine.

| Service | Purpose |
|---|---|
| Calculator | Calculated tags |
| Notification | Notifications and events |
| WatchDog | Monitoring |
| Totalizer | Totalizers |
| PCInfo | [Server measurements](../interfaces/pc-info.md) |
| MQTT broker (Mosquitto) | Raspberry Pi |

The services of the MQTT and OpenWeather interfaces are controlled in their own sections.
