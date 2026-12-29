#!/bin/sh

# 0.4.1

YI_HACK_PREFIX="/tmp/sd/yi-hack-v5"

validateDT()
{
    for x in 1 2 3 4 5 6 10 15 20 30 60 120 180 240 360 1440; do
        if [ "$x" == "$1" ]; then
            return 0
        fi
    done
    if [ "${1:0:5}" == "1440+" ]; then
        OFF="${1:5:10}"
        if [ ! -z $OFF ]; then
            case $OFF in
                ''|*[!0-9]* )
                    OFF_OK=0;;
                * )
                    OFF_OK=1;;
            esac
            if [ "$OFF_OK" == "1" ] && [ $OFF -le 1440 ]; then
                return 0
            fi
        fi
    fi

    return 1
}

get_conf_type()
{
    CONF="$(echo $QUERY_STRING | cut -d'=' -f1)"
    VAL="$(echo $QUERY_STRING | cut -d'=' -f2)"
    if [ $CONF == "conf" ] ; then
        echo $VAL
    fi
}

. $YI_HACK_PREFIX/www/cgi-bin/validate.sh
. $YI_HACK_PREFIX/www/cgi-bin/json_flat.sh

if ! $(validateQueryString $QUERY_STRING); then
    printf "Content-type: application/json\r\n\r\n"
    printf "{\n"
    printf "\"%s\":\"%s\"\\n" "error" "true"
    printf "}"
    exit
fi

CONF_TYPE="$(get_conf_type)"
CONF_FILE=""

if [ "$CONF_TYPE" == "mqtt" ] ; then
    CONF_FILE="$YI_HACK_PREFIX/etc/mqttv4.conf"
else
    CONF_FILE="$YI_HACK_PREFIX/etc/$CONF_TYPE.conf"
fi

read -r POST_DATA
# Validate and read the json in one go
if ! ROWS=$(json_flat "$POST_DATA"); then
    printf "Content-type: application/json\r\n\r\n"
    printf "{\n"
    printf "\"%s\":\"%s\"\\n" "error" "true"
    printf "}"
    exit
fi
set -f
IFS=$(echo -en "\n\b")
NL="
"
# Settings for the config file are collected here and written in one pass
CONF_ROWS=""
for ROW in $ROWS; do
    KEY=${ROW%%=*}
    VALUE=${ROW#*=}
    VALUE=${VALUE%\"}
    # get_config reads up to the next =, so nothing after it can be stored
    VALUE=${VALUE%%=*}
    if [ "$KEY" == "HOSTNAME" ] ; then
        if [ -z $VALUE ] ; then
            # Use 2 last MAC address numbers to set a different hostname
            MAC=$(cat /sys/class/net/wlan0/address|cut -d ':' -f 5,6|sed 's/://g')
            if [ "$MAC" != "" ]; then
                hostname yi-$MAC
            else
                hostname yi-hack-v5
            fi
            hostname > $YI_HACK_PREFIX/etc/hostname
        else
            hostname $VALUE
            echo "$VALUE" > $YI_HACK_PREFIX/etc/hostname
        fi
    elif [ "$KEY" == "MOTION_IMAGE_DELAY" ] ; then
        if $(validateNumber $VALUE); then
            VALUE=$(echo $VALUE | sed 's/,/./g')
            VAR=$(awk 'BEGIN{ print "'$VALUE'"<="'5.0'" }')
            if [ "$VAR" == "1" ]; then
                CONF_ROWS="$CONF_ROWS$KEY=$VALUE$NL"
            fi
        fi
    elif [ "$KEY" == "PROXYCHAINS_SERVERS" ] ; then
        VALUE=$(echo $VALUE | sed 's/^\"//g')
        VALUE=$(echo $VALUE | sed 's/\"$//g')
        VALUE=$(echo $VALUE | sed 's/;/\\n/g')
        cat $CONF_FILE.template > $CONF_FILE
        echo -e $VALUE >> $CONF_FILE
    elif [ "$KEY" == "TIMELAPSE_DT" ] ; then
        if $(validateDT $VALUE); then
            CONF_ROWS="$CONF_ROWS$KEY=$VALUE$NL"
        fi
	else
        if [ "$KEY" == "TIMEZONE" ] ; then
            echo $VALUE > /etc/TZ
        fi
        CONF_ROWS="$CONF_ROWS$KEY=$VALUE$NL"
    fi

done

ERROR=false
if [ -n "$CONF_ROWS" ]; then
    # Only settings already in the file are changed, like before
    if printf '%s' "$CONF_ROWS" | awk '
        FILENAME == "-" || FILENAME == "" { i = index($0, "="); v[substr($0, 1, i - 1)] = substr($0, i + 1); next }
        match($0, /^[A-Za-z0-9_]+[ \t]*=[ \t]*/) {
            h = substr($0, 1, RLENGTH); k = h; sub(/[ \t]*=[ \t]*$/, "", k)
            if (k in v) { print h v[k]; next }
        }
        { print }' - $CONF_FILE > $CONF_FILE.new && [ -s $CONF_FILE.new ]; then
        mv -f $CONF_FILE.new $CONF_FILE || ERROR=true
    else
        rm -f $CONF_FILE.new
        ERROR=true
    fi
fi

# Yeah, it's pretty ugly.

printf "Content-type: application/json\r\n\r\n"

printf "{\n"
printf "\"%s\":\"%s\"\\n" "error" "$ERROR"
printf "}"
