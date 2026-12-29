#!/bin/sh

# 0.4.1
# unifi-lite: legacy import, UniFi-Lite defaults and locked settings

YI_HACK_PREFIX=${CHECK_CONF_PREFIX:-/tmp/sd/yi-hack-v5}
SYSTEM_CONF_FILE="$YI_HACK_PREFIX/etc/system.conf"
CAMERA_CONF_FILE="$YI_HACK_PREFIX/etc/camera.conf"

PARMS1="
UNIFI_LITE_CONF=1
HTTPD=yes
TELNETD=no
SSHD=no
FTPD=no
BUSYBOX_FTPD=no
DISABLE_CLOUD=yes
REC_WITHOUT_CLOUD=no
MQTT=no
RTSP=yes
RTSP_STREAM=high
RTSP_AUDIO=no
ONVIF=yes
ONVIF_WSDD=yes
ONVIF_PROFILE=high
ONVIF_NETIF=wlan0
ONVIF_UID=
TIME_OSD=yes
SNAPSHOT=yes
SNAPSHOT_VIDEO=no
SNAPSHOT_LOW=yes
NTPD=yes
NTP_SERVER=pool.ntp.org
PROXYCHAINSNG=no
SWAP_FILE=yes
RTSP_PORT=554
HTTPD_PORT=80
USERNAME=
PASSWORD=
TIMEZONE=
FREE_SPACE=15
FTP_UPLOAD=no
CHECK_UPDATES=no
SSH_PASSWORD=
CRONTAB=
RTSP_ALT=no
SPEAKER_AUDIO=no
TIMELAPSE=no
TIMELAPSE_FTP=no
DEBUG_LOG=no"

PARMS2="
UNIFI_LITE_CONF=1
SWITCH_ON=yes
SAVE_VIDEO_ON_MOTION=yes
SENSITIVITY=low
SOUND_DETECTION=no
SOUND_SENSITIVITY=80
BABY_CRYING_DETECT=no
LED=yes
ROTATE=no
IR=yes
MOTION_DETECTION=yes
AI_HUMAN_DETECTION=no
AI_VEHICLE_DETECTION=no
AI_ANIMAL_DETECTION=no
FACE_DETECTION=no
MIC=no
MOTION_TRACKING=no
CRUISE=no"

# unifi-lite: config files from another firmware (the official yi-hack-v5,
# or a copy from an older card) are not trusted. Only the settings listed in
# KEEP_* are taken over; everything else goes back to the UniFi-Lite
# defaults above. Our own files carry the UNIFI_LITE_CONF key. A legacy file
# is kept in etc/legacy/ for reference, never read again.
# Wi-Fi network name and password are not in these files: the camera keeps
# them in its own flash. The camera name is in etc/hostname, also kept.
# yi-hack-v5 has no static IP settings.
CONF_MARK="UNIFI_LITE_CONF=1"
LEGACY_DIR=$YI_HACK_PREFIX/etc/legacy
KEEP_SYSTEM="USERNAME PASSWORD TIMEZONE"
KEEP_CAMERA="ROTATE"

import_legacy()
{
    local FILE=$1
    local KEEP=$2
    local NEW=$FILE.new
    if [ ! -s $FILE ] || grep -q "^$CONF_MARK" $FILE; then
        return
    fi
    mkdir -p $LEGACY_DIR
    cp $FILE $LEGACY_DIR/${FILE##*/}.$(date +%Y%m%d%H%M%S)
    echo "$CONF_MARK" > $NEW
    for K in $KEEP; do
        grep -m1 "^$K=" $FILE >> $NEW
    done
    mv -f $NEW $FILE
    echo "check_conf: imported only $KEEP from legacy ${FILE##*/}"
}

if [ ! -f $SYSTEM_CONF_FILE ]; then
    touch $SYSTEM_CONF_FILE
fi
import_legacy $SYSTEM_CONF_FILE "$KEEP_SYSTEM"
if [ -f $CAMERA_CONF_FILE ]; then
    import_legacy $CAMERA_CONF_FILE "$KEEP_CAMERA"
fi

for i in $PARMS1
do
    if [ ! -z "$i" ]; then
        PAR=$(echo "$i" | cut -d= -f1)
        MATCH=$(cat $SYSTEM_CONF_FILE | grep ^$PAR=)
        if [ -z "$MATCH" ]; then
            echo "$i" >> $SYSTEM_CONF_FILE
        fi
    fi
done

# unifi-lite: settings forced on every boot, whatever the web page or an
# old system.conf says. Cloud stays off, removed features stay off, and the
# services UniFi Protect needs stay on.
LOCKED="
DISABLE_CLOUD=yes
REC_WITHOUT_CLOUD=no
TELNETD=no
FTPD=no
BUSYBOX_FTPD=no
MQTT=no
RTSP_AUDIO=no
RTSP_ALT=no
SPEAKER_AUDIO=no
SNAPSHOT_VIDEO=no
TIMELAPSE=no
TIMELAPSE_FTP=no
FTP_UPLOAD=no
PROXYCHAINSNG=no
CHECK_UPDATES=no
TIME_OSD=yes
CRONTAB=
HTTPD=yes
RTSP=yes
ONVIF=yes
ONVIF_WSDD=yes"

for i in $LOCKED
do
    if [ ! -z "$i" ]; then
        PAR=$(echo "$i" | cut -d= -f1)
        if grep -q "^$PAR=" $SYSTEM_CONF_FILE; then
            sed -i "s|^$PAR=.*|$i|" $SYSTEM_CONF_FILE
        else
            echo "$i" >> $SYSTEM_CONF_FILE
        fi
    fi
done

if [ ! -f $CAMERA_CONF_FILE ]; then
    touch $CAMERA_CONF_FILE
fi
for i in $PARMS2
do
    if [ ! -z "$i" ]; then
        PAR=$(echo "$i" | cut -d= -f1)
        MATCH=$(cat $CAMERA_CONF_FILE | grep ^$PAR=)
        if [ -z "$MATCH" ]; then
            echo "$i" >> $CAMERA_CONF_FILE
        fi
    fi
done

# unifi-lite: camera settings forced on every boot. AI and face detections
# need a Yi cloud plan, sound/baby-crying detection, tracking and cruise
# are not used (the save-on-motion switch is only hidden from the web page,
# its value is left alone). Motion detection stays
# on: it is what sends ONVIF motion events to UniFi Protect. The camera
# on/off switch and the microphone (audio is not used) are not on the web
# page any more: the camera stays on, the microphone off.
LOCKED_CAM="
SWITCH_ON=yes
MIC=no
MOTION_DETECTION=yes
AI_HUMAN_DETECTION=no
AI_VEHICLE_DETECTION=no
AI_ANIMAL_DETECTION=no
FACE_DETECTION=no
SOUND_DETECTION=no
BABY_CRYING_DETECT=no
MOTION_TRACKING=no
CRUISE=no"

for i in $LOCKED_CAM
do
    if [ ! -z "$i" ]; then
        PAR=$(echo "$i" | cut -d= -f1)
        if grep -q "^$PAR=" $CAMERA_CONF_FILE; then
            sed -i "s|^$PAR=.*|$i|" $CAMERA_CONF_FILE
        else
            echo "$i" >> $CAMERA_CONF_FILE
        fi
    fi
done

# unifi-lite: a camera name is needed (hostname, ONVIF discovery name)
if [ ! -s $YI_HACK_PREFIX/etc/hostname ]; then
    echo "yi-hack-v5" > $YI_HACK_PREFIX/etc/hostname
fi
