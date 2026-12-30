#!/bin/sh

# unifi-lite: turn the microphone clean-up of Yi's rmm off after every start
# (see www/cgi-bin/soundclean.sh, which does all the checks and the change).
# Started by system.sh in the background. rmm needs a while to start its audio:
# the clean-up is only turned off once it looks the same twice in a row, and it
# has to stay off for two checks. Gives up after 5 minutes: then the clean-up
# stays on, which only costs processor time.

SC=/tmp/sd/yi-hack-v5/www/cgi-bin/soundclean.sh
LOG=/tmp/soundclean.log

ask()
{
    ANSWER=$(QUERY_STRING=action=$1 sh $SC 2>/dev/null | tail -n 1)
}

LAST=""
OFF=0
TRY=0
while [ $TRY -lt 20 ]; do
    TRY=$((TRY + 1))
    sleep 15
    ask status
    case "$ANSWER" in
        *"is OFF"*)
            OFF=$((OFF + 1))
            [ $OFF -ge 2 ] && break
            ;;
        *"is ON"*)
            OFF=0
            [ "$ANSWER" == "$LAST" ] && ask off
            ;;
        *"another version"*)
            break
            ;;
        *)
            OFF=0
            ;;
    esac
    LAST=$ANSWER
done
echo "$(date) - try $TRY: $ANSWER" > $LOG
