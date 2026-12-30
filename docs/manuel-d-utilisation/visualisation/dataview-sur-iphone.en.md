# Dataview on iPhone

Dataview on iPhone lets you browse your tag groups, their current values and their history over 2, 8, 24 or 72 hours, one tag at a time. The application works anywhere the phone can reach the uHistorian server: local network or VPN.

!!! info

    The screenshots on this page come from an earlier version of the application.

## Before you start: the certificate

The application talks to uHistorian over **HTTPS** (port 443). The server uses a self-signed certificate, which must be installed once on each iPhone.

1.  Ask the administrator for the `uhistorian.crt` file (on the server: `/etc/ssl/uhistorian/uhistorian.crt`);
2.  Copy it to the iPhone (AirDrop, email or Files) and install the profile;
3.  Enable it in **Settings > General > About > Certificate Trust Settings**.

The address entered in the application must be a name or an IP address listed in the certificate.

!!! warning

    If the server's IP address changes, the certificate no longer matches. The administrator must generate a new one, which must then be installed again on each iPhone.

## Sign in

Screenshot to come: sign-in screen.

1.  Enter the address of the uHistorian server;
2.  Enter your user name and password: the same as for the web site;
3.  Tap the connect button. If an error appears, read the message, check the address and the certificate, then try again.

!!! info

    The session is valid for 8 hours.

## Navigation

1.  The application opens on the list of [tag groups](../configuration/groupes-de-tags.md);

    ![Tag groups](../../assets-en/dataview-sur-iphone/image2018-5-30-19-56-14.webp){ width=250 }

2.  Choose a group: its tags appear in the lower list, with their name, current value and timestamp of the last reading;

    ![Tags of the group](../../assets-en/dataview-sur-iphone/image-20220526-192430.png){ width=252 }

3.  Tap a tag, then the chart button:

    ![Chart button](../../assets-en/dataview-sur-iphone/2018-05-30-20-01-22.webp){ width=250 }

4.  The chart screen shows: (1) the tag name, (2) the current value, (3) the [limits](../configuration/tags.md) indicator, (4) the curve, (5) the period selector and (6) the refresh button;

    ![Chart](../../assets-en/dataview-sur-iphone/image2018-5-30-20-17-51.webp){ width=250 }

5.  Go back to the main screen with the arrow at the top left;

6.  The properties button shows the configuration of the selected tag:

    ![Properties button](../../assets-en/dataview-sur-iphone/2018-05-30-20-23-23.webp){ width=250 }

    ![Tag details](../../assets-en/dataview-sur-iphone/image2018-5-30-20-24-49.webp){ width=250 }

7.  The exit button closes the session:

    ![Exit button](../../assets-en/dataview-sur-iphone/2018-05-30-20-28-08.webp){ width=250 }
