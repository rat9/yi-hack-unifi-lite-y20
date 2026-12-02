#!/bin/sh

# unifi-lite: show the newest lines of the watchdog log (written by
# script/wd_rtsp.sh)

LOG=/tmp/sd/wd_rtsp.log

printf "Content-type: text/plain\r\n"
printf "Cache-Control: no-cache\r\n\r\n"

printf "Uptime: %s\n" "$(uptime)"
printf "Free memory (KB): %s\n" "$(grep MemFree /proc/meminfo | awk '{print $2}')"
# Same process check as wd_rtsp.sh (names from /proc, cut to 15 characters)
RTSP="NOT running"; NOTIFY="NOT running"; WSDD="NOT running"
for P in /proc/[0-9]*; do
    { read -r C < $P/comm; } 2>/dev/null || continue
    case "$C" in
        rRTSPServer) RTSP="running" ;;
        onvif_notify_se) NOTIFY="running" ;;
        wsd_simple_serv) WSDD="running" ;;
    esac
done
printf "rRTSPServer: %s\n" "$RTSP"
printf "ONVIF events (onvif_notify_server): %s\n" "$NOTIFY"
printf "ONVIF discovery (wsd_simple_server): %s\n" "$WSDD"
printf "Wi-Fi: %s\n\n" "$(grep wlan0 /proc/net/wireless | awk '{print "link " $3 " level " $4}')"

if [ -f "$LOG" ]; then
    tail -n 300 "$LOG"
else
    echo "No watchdog log yet ($LOG)."
fi
