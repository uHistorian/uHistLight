# OpenWeather interface

The OpenWeather interface periodically reads the weather of a place from the [OpenWeather](https://openweathermap.org/) service and records it in tags. It needs an OpenWeather **API key** and Internet access.

## Add a weather site

Open **Settings > Interface Open Weather**.

![Weather site](../../assets-en/interfaces-openweather/param-openweather-site.png){ width=900 }

1.  Click **+**;
2.  Fill in the fields:

| Field | Description |
|---|---|
| Name | Name of the weather site |
| SiteID | Unique identifier (20 characters at most), used in the tag names |
| Active (service started) | Starts reading |
| Latitude, Longitude | Coordinates in decimal format (for example 46.00 and -74.20) |
| Interval (s) | From 60 to 3600 seconds; 300 by default |
| OpenWeather API key | Shared by all sites. Leaving it empty keeps the saved key. |
| Create the missing tags | Creates the site tags automatically |

3.  Save.

The API key is kept in a protected file on the server and is never displayed again.

## Site tags

| Instrument Tag | Measurement | Unit |
|---|---|---|
| `OW_Temp.<SiteID>` | Current temperature | °C |
| `OW_TempMin.<SiteID>` | Minimum temperature | °C |
| `OW_TempMax.<SiteID>` | Maximum temperature | °C |
| `OW_Humidity.<SiteID>` | Humidity | % |
| `OW_Pressure.<SiteID>` | Atmospheric pressure | kPa |
| `OW_WindSpeed.<SiteID>` | Wind speed | km/h |
| `OW_WindDir.<SiteID>` | Wind direction | ° |

The buttons below the form save, restart, stop or delete the site.
