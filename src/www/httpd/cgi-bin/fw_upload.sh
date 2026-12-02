#!/bin/sh

# unifi-lite: install a firmware .tgz uploaded from the Maintenance page.
#
# The browser sends the file as the raw POST body (not multipart), so it is
# written straight to the SD card. The package must be a UniFi-Lite build
# (version contains "-unifi-") for this camera model (top folder named like
# /home/app/.camver, e.g. yi_home_1080p/).
#
# Only the yi-hack-v5 folder of the package is used. It is unpacked without
# its etc folder and moved to /tmp/sd/yi-hack-v5.new; at the next boot
# system.sh runs script/fw_swap.sh, which moves the current etc (the
# configuration) into it and swaps the folders. The home_y20/rootfs_y20
# images in the package are deleted, never put on the SD root: the camera's
# flash is never rewritten.
#
# No wc, head or basename here: the camera's busybox may not have them.

export PATH=/usr/bin:/usr/sbin:/bin:/sbin:/home/base/tools:/home/app/localbin:/home/base:/tmp/sd/yi-hack-v5/bin:/tmp/sd/yi-hack-v5/sbin:/tmp/sd/yi-hack-v5/usr/bin:/tmp/sd/yi-hack-v5/usr/sbin:$PATH

# FW_TEST_SD / FW_TEST_CAMVER are only set by the test scripts (the web
# server does not pass such variables to CGIs)
SD=${FW_TEST_SD:-/tmp/sd}
MODEL_SUFFIX=$(cat ${FW_TEST_CAMVER:-/home/app/.camver} 2>/dev/null)
UPLOAD=$SD/.fw_upload.tgz
STAGE=$SD/.fw_stage
NEWDIR=$SD/yi-hack-v5.new

cleanup()
{
    rm -rf $STAGE
    rm -f $UPLOAD
}

reply()
{
    printf "Content-type: application/json\r\n\r\n"
    printf "{\"error\":\"%s\",\"message\":\"%s\"}" "$1" "$2"
    exit
}

fail()
{
    cleanup
    reply true "$1"
}

if [ "$REQUEST_METHOD" != "POST" ]; then
    reply true "POST required"
fi

if [ -z "$MODEL_SUFFIX" ]; then
    cat > /dev/null
    reply true "Cannot read the camera model (/home/app/.camver)."
fi

if [ -z "$CONTENT_LENGTH" ] || [ "$CONTENT_LENGTH" -lt 100000 ] || [ "$CONTENT_LENGTH" -gt 50000000 ]; then
    # Drain the body so the browser gets the answer
    cat > /dev/null
    reply true "Wrong file size: this does not look like a firmware file."
fi

if [ -n "$FW_TEST_SD" ]; then
    FREE_SD=$(df -k $SD 2>/dev/null | awk 'NR==2 {print $4}')
else
    FREE_SD=$(df -k $SD 2>/dev/null | awk 'NR==2 && $1 ~ /mmc/ {print $4}')
fi
if [ -z "$FREE_SD" ]; then
    cat > /dev/null
    reply true "No SD card detected."
fi
# the upload, the unpacked package and the new folder
NEEDED_KB=$((CONTENT_LENGTH / 1024 * 4 + 20000))
if [ "$FREE_SD" -lt "$NEEDED_KB" ]; then
    cat > /dev/null
    reply true "Not enough free space on the SD card (${FREE_SD} KB free, ${NEEDED_KB} KB needed)."
fi

cleanup
cat > $UPLOAD
sync

# The camera's busybox has no wc: read the size from ls -l (5th column)
SIZE=$(ls -l $UPLOAD 2>/dev/null | awk '{print $5}')
if [ "$SIZE" != "$CONTENT_LENGTH" ]; then
    fail "Upload incomplete ($SIZE of $CONTENT_LENGTH bytes). Try again."
fi

# Decompress it all once: gzip checks the CRC, so a corrupt or cut file is
# caught here
if ! gzip -dc $UPLOAD > /dev/null 2>&1; then
    fail "Not a valid firmware file (not a complete .tgz)."
fi

LIST=$(gzip -dc $UPLOAD 2>/dev/null | tar tf - 2>/dev/null)
if ! echo "$LIST" | grep -q -e "^$MODEL_SUFFIX/yi-hack-v5/version\$" -e "^\./$MODEL_SUFFIX/yi-hack-v5/version\$"; then
    FILE_MODEL=$(echo "$LIST" | sed -n 's#^\(\./\)\{0,1\}\([^/]*\)/yi-hack-v5/version$#\2#p' | sed -n '1p')
    if [ -n "$FILE_MODEL" ]; then
        fail "This firmware is for model '$FILE_MODEL', but this camera is '$MODEL_SUFFIX'."
    fi
    fail "Not a yi-hack-v5 firmware file (no $MODEL_SUFFIX/yi-hack-v5 folder in it)."
fi

mkdir -p $STAGE
if ! TAR_ERR=$(gzip -dc $UPLOAD | (cd $STAGE && tar xf -) 2>&1); then
    TAR_ERR=$(echo "$TAR_ERR" | sed -n '1{s/["\\]//g;p}')
    fail "Could not unpack the firmware file. tar: $TAR_ERR"
fi
rm -f $UPLOAD

PKG=$STAGE/$MODEL_SUFFIX/yi-hack-v5
FILE_VERSION=$(cat $PKG/version 2>/dev/null | tr -d '\r\n"\\')
case "$FILE_VERSION" in
    *-unifi-*) ;;
    *) fail "Firmware '$FILE_VERSION' is not a UniFi-Lite build. Install official releases from the SD card." ;;
esac
if [ ! -f $PKG/script/system.sh ] || [ ! -d $PKG/www ] || [ ! -d $PKG/bin ]; then
    fail "Firmware '$FILE_VERSION' is incomplete (script, www or bin missing)."
fi

# Keep the camera's configuration: the new folder gets the current etc at
# the swap
rm -rf $PKG/etc
rm -f $PKG/fw_upgrade_in_progress

rm -rf $NEWDIR
if ! mv $PKG $NEWDIR; then
    rm -rf $NEWDIR
    fail "Could not move the new firmware into place."
fi
# home_y20 / rootfs_y20 go with the stage folder
cleanup
sync

printf "Content-type: application/json\r\n\r\n"
printf "{\"error\":\"%s\",\"message\":\"%s\"}" "false" "Firmware $FILE_VERSION checked. The camera reboots twice to install it (about 2 minutes)."

if [ -z "$FW_TEST_SD" ]; then
    # Redirections outside the sh -c string, so the web server can close
    # the answer now
    nohup sh -c "sleep 3; sync; reboot" > /dev/null 2>&1 &
fi
exit 0
