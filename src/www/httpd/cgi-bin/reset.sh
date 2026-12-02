#!/bin/sh

# 0.4.1
# unifi-lite: reset to the UniFi-Lite defaults. The settings files are
# removed; check_conf.sh writes them again with the defaults at the next
# boot. The camera name (etc/hostname) is kept. (The old version unpacked
# defaults.tar.bz2, which deleted the archive, so a reset only worked once;
# its files were the official defaults, not ours.)

cd /tmp/sd/yi-hack-v5/etc

rm -f camera.conf
rm -f system.conf
rm -f mqttv4.conf
rm -f proxychains.conf

printf "Content-type: application/json\r\n\r\n"
printf "{\n"
printf "}\n"
