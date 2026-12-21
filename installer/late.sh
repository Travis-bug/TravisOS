#!/bin/sh
# TravisOS — runs at the very end of the Debian install (preseed/late_command).
# Copies the TravisOS layer onto the new system and runs its installer there.
# A failure here never breaks the install: plain Debian still boots, and the
# layer can be re-run later with:  sudo bash /opt/travisos/install.sh

mkdir -p /target/opt/travisos /target/etc/travisos
cp -a /travisos/layer/. /target/opt/travisos/
[ -f /var/lib/travisos/layout ] && cp /var/lib/travisos/layout /target/etc/travisos/layout

in-target bash -c 'bash /opt/travisos/install.sh > /var/log/travisos-install.log 2>&1' \
	|| logger -t travisos "layer install reported an error; see /var/log/travisos-install.log"
exit 0
