# MQTT interface

The MQTT interface subscribes to an MQTT broker and records the values published by your sensors. On a Raspberry Pi, the installer can set up the **Mosquitto** broker (port 1883, account `uh_mosquito`, password required, no TLS, for the local network). Elsewhere, use your own broker.

## Publish measurements

Each message contains **one number** (for example `21.5`) published on a topic of the form:

```
uhist/<device>/<measure>
```

Example: `uhist/serre-nord/temperature`. Any other content (text, JSON) is refused.

At the first message of a new topic, if automatic creation is enabled, uHistorian creates:

- a **tag** named after the topic (`uhist:serre-nord:temperature.pv`);
- a **device** (`serre-nord`), active but not approved;
- a **sensor** (`uhist.serre-nord.temperature`), linked to the tag.

Then check the device, give it a description and approve it on the [Devices](../configuration/devices.md) page. You can rename the tag and adjust its units on the [Tags](../configuration/tags.md) page. The tag's signal-to-value equation applies to the number received.

## Create an interface

Open **Settings > Interface MQTT**.

![MQTT interface](../../assets-en/interfaces-mqtt/param-mqtt-instance.png){ width=900 }

1.  Click **+**;
2.  Fill in the fields:

| Field | Description |
|---|---|
| Name | Name of the interface |
| Active (service started) | Starts the service of the interface |
| Address, Port | Broker address (`127.0.0.1` if on the same machine) and port (1883) |
| Keep-alive (s) | From 10 to 3600 seconds |
| CA certificate (TLS) | Path of the certificate; empty: no TLS |
| User, Password | Broker account. Leaving the password empty keeps the one already saved. |
| Client ID | Empty: assigned automatically |
| Subscription filters | One topic per line (1 to 20), `uhist/#` by default |
| Create a tag for a new topic | Automatic creation of tags |
| Zero, Range, Typical, Decim. | Default values of new tags |

3.  Save.

The buttons below the form save, restart, stop or delete the interface. The password is kept in a protected file on the server, never in the database.

## Troubleshooting

- Check that the interface status is **active**;
- look at the [Messages](../configuration/messages.md) page;
- look at the service log: `sudo journalctl -u uhmqtt<number> -n 50` (the number is the instance number);
- a tag set to **Scan Off** no longer receives values.
