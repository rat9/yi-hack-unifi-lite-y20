#!/bin/sh

# unifi-lite: microphone clean-up (HiSilicon VQE) inside Yi's rmm, on or off.
# It uses 20-30 % of the processor on the y20 even with RTSP audio off.
#
# UPVQE_ProcessFrame runs a list of clean-up steps on every audio frame. With
# 0 steps it takes its own built-in path and only copies the frame. "off"
# writes that 0 into the running rmm: data in RAM, not code, nothing on flash
# or SD. A restart of rmm or of the camera brings the clean-up back;
# script/soundclean_boot.sh turns it off again after every start.
# Same idea as https://github.com/alienatedsec/yi-hack-v5/issues/485, with the
# addresses of this rmm build. Any unexpected value: nothing is written.

RMM_MD5=e096c7b6d58a75c19ea8cdab1688aa43
VQE_ON=$((0x1e206c))
VQE_HANDLE=$((0x1e2070))
CHN_ON=$((0x1e2088))
STATE=/tmp/soundclean.state

printf "Content-type: text/plain\r\n"
printf "Cache-Control: no-cache\r\n\r\n"

stop()
{
    echo "$1"
    exit
}

# peek ADDRESS -> VAL (unsigned 32 bit, "" if it cannot be read)
peek()
{
    VAL=""
    [ $(($1 % 4)) -eq 0 ] || return
    VAL=$(dd if=/proc/$RMM/mem bs=4 skip=$(($1 / 4)) count=1 2>/dev/null | hexdump -v -e '1/4 "%u"')
}

# poke ADDRESS NUMBER (0 to 7), then read it back
poke()
{
    printf "\\00$2\\000\\000\\000" | dd of=/proc/$RMM/mem bs=4 seek=$(($1 / 4)) count=1 conv=notrunc 2>/dev/null
    peek $1
    [ "$VAL" == "$2" ]
}

# in_map ADDRESS PERMISSIONS: is it inside a mapping of rmm with them?
in_map()
{
    [ -n "$1" ] || return 1
    while read -r RANGE PERM REST; do
        case "$PERM" in
            # compared with $((  )): [ ] stops at 2 GB, libraries can sit above it
            $2*) [ $(($1 >= 0x${RANGE%-*} && $1 < 0x${RANGE#*-})) -eq 1 ] && return 0 ;;
        esac
    done < /proc/$RMM/maps
    return 1
}

case "$QUERY_STRING" in
    action=on*) ACTION=on ;;
    action=off*) ACTION=off ;;
    *) ACTION=status ;;
esac

RMM=""
for P in /proc/[0-9]*; do
    { read -r C < $P/comm; } 2>/dev/null || continue
    [ "$C" == "rmm" ] && RMM=${P#/proc/} && break
done
[ -n "$RMM" ] || stop "Not available: Yi's video program is not running."
[ "$(md5sum < /proc/$RMM/exe 2>/dev/null | cut -d' ' -f1)" == "$RMM_MD5" ] || stop "Not available: this is another version of Yi's video program. Nothing changed."

# Follow the audio channel to the step list and check everything on the way
peek $CHN_ON;     [ "$VAL" == "1" ] || stop "Not available: the audio channel is not on (yet). Nothing changed."
peek $VQE_ON;     [ "$VAL" == "1" ] || stop "Not available: the clean-up is not started (yet). Nothing changed."
peek $VQE_HANDLE; HANDLE=$VAL
in_map "$HANDLE" rw || stop "Not available: unexpected memory layout (1). Nothing changed."
peek $HANDLE;     CTX=$VAL
in_map "$CTX" rw && in_map "$((CTX + 0x3fc))" rw || stop "Not available: unexpected memory layout (2). Nothing changed."
peek $((CTX + 0x13c))
case "$VAL" in
    80|160|320|960) ;;
    *) stop "Not available: unexpected memory layout (3). Nothing changed." ;;
esac
peek $((CTX + 0x190))
in_map "$VAL" r-x || stop "Not available: unexpected memory layout (4). Nothing changed."
STEPS=$((CTX + 0x3fc))
peek $STEPS; COUNT=$VAL
case "$COUNT" in
    [0-7]) ;;
    *) stop "Not available: unexpected memory layout (5). Nothing changed." ;;
esac

SAVED=""
if [ -f $STATE ]; then
    read -r S_RMM S_CTX S_COUNT < $STATE
    [ "$S_RMM" == "$RMM" ] && [ "$S_CTX" == "$CTX" ] && SAVED=$S_COUNT
fi

if [ "$ACTION" == "off" ] && [ $COUNT -gt 0 ]; then
    echo "$RMM $CTX $COUNT" > $STATE || stop "Could not save the old value. Nothing changed."
    poke $STEPS 0 || stop "The change did not work, the value is now $VAL."
elif [ "$ACTION" == "on" ] && [ $COUNT -eq 0 ]; then
    case "$SAVED" in
        [1-7]) poke $STEPS $SAVED || stop "The change did not work, the value is now $VAL." ;;
        *) stop "The old value is not known. Restart the camera to turn the clean-up on." ;;
    esac
fi

peek $STEPS
if [ "$VAL" == "0" ]; then
    echo "Sound clean-up is OFF."
else
    echo "Sound clean-up is ON ($VAL steps)."
fi
