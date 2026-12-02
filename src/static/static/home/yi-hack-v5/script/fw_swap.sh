#!/bin/sh

# unifi-lite: finish a firmware update uploaded from the web page.
#
# www/cgi-bin/fw_upload.sh leaves the new firmware in <sd>/yi-hack-v5.new
# (without etc). system.sh copies this script to /tmp and runs it from there
# at boot, before anything else uses the yi-hack-v5 folder, because the
# folder it runs from is renamed here.
#
#   1. the current configuration (etc) moves into the new folder
#   2. yi-hack-v5 -> yi-hack-v5.old, yi-hack-v5.new -> yi-hack-v5
#   3. the old folder is deleted and the camera reboots
#
# If step 2 fails the old folder is put back; the next boot tries again
# (the configuration is then already in yi-hack-v5.new).
#
# $1 = SD card root (default /tmp/sd). FW_TEST=1 skips the reboot.

SD=${1:-/tmp/sd}
cd $SD || exit 1

if [ ! -f yi-hack-v5.new/version ] || [ ! -f yi-hack-v5.new/script/system.sh ]; then
    # Nothing complete to install: drop a broken leftover
    rm -rf yi-hack-v5.new
    exit 0
fi

if [ ! -d yi-hack-v5.new/etc ] && [ -d yi-hack-v5/etc ]; then
    mv yi-hack-v5/etc yi-hack-v5.new/etc
fi
sync

rm -rf yi-hack-v5.old
if mv yi-hack-v5 yi-hack-v5.old; then
    if mv yi-hack-v5.new yi-hack-v5; then
        rm -rf yi-hack-v5.old
    else
        mv yi-hack-v5.old yi-hack-v5
    fi
fi

# Never leave flash images on the SD root: they would reflash the camera
rm -f home_y20 rootfs_y20
sync
sync
sync

if [ -z "$FW_TEST" ]; then
    sleep 1
    reboot
fi
exit 0
