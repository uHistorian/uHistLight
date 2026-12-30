# Trial on a Raspberry Pi

Pi 4 or 5 with Ubuntu Server 24.04 LTS (64-bit). A USB SSD is better than an SD card.

On the development VM, in the working copy of branch `pi-postgresql`:

    git archive --prefix=uhist-pi/ -o ~/uhist-pi.tar.gz HEAD
    scp ~/uhist-pi.tar.gz <user>@<pi>:

On the Pi, everything in one command (questions first, 10 to 30 minutes):

    tar xzf uhist-pi.tar.gz
    bash uhist-pi/install_pi.sh

It can be run again if a step fails. To replace a Pi, plug in the USB key of the backups:
the script offers to restore the newest copy. The steps can also be run one by one:
`setup_pi.sh`, `web.sh setup`, `web.sh user`, `services.sh install`, `mosquitto.sh`,
`interfaces.sh`, `apache.sh install`, `backup.sh install`.

Web site (login and tags): see [README-web.md](README-web.md).
