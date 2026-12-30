# uHistorian

An industrial data historian for small installations: it collects values from your devices, stores
them, and shows them in a web site.

- **Collection:** MQTT devices, OpenWeather, computer monitoring (PC Info).
- **Processing:** calculated tags, totalizers, value and device watching.
- **Notifications:** email, Pushover, Telegram.
- **Web site:** tags, devices, charts, Excel export.
- **REST API over HTTPS**, used by the DataView iPhone app.

## Supported computers

| Computer | System | Database |
|---|---|---|
| PC or virtual machine (x86-64) | Ubuntu Server 24.04 LTS | SQL Server 2025 |
| Raspberry Pi 4 or 5 (tested on a Pi 4, 2 GB) | Ubuntu Server 24.04 LTS, 64-bit | PostgreSQL |

## Installation

This is a **beta** version. Download the kit and `SHA256SUMS` from the
[Releases](https://github.com/uHistorian/uHistLight/releases) page.

- **PC or virtual machine:** follow [INSTALL.md](INSTALL.md) ([français](docs/installation/ordinateur.md)).
  SQL Server Developer edition is installed by default and is **not licensed for production**:
  use `sudo ./install.sh --edition Express` or a paid edition for a production system.
- **Raspberry Pi** (no `sudo`):

```bash
sha256sum -c SHA256SUMS
tar xzf uhistorian-VERSION.tar.gz
bash uhistorian-VERSION/install_pi.sh
```

On a Raspberry Pi, the extracted folder becomes the installation: do not move or delete it.

To update an installation: see section 6 of [INSTALL.md](INSTALL.md).

## License

uHistorian is source-available under the [PolyForm Shield License 1.0.0](LICENSE).
You may use, modify and share it for any purpose except providing a product that competes with it,
free or paid. See `LICENSE` for the exact terms, which prevail over this summary, and
`THIRD-PARTY-NOTICES.md` for the bundled components.
