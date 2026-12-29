#!/bin/sh

# unifi-lite: which programs use the processor and memory. Runs only when the
# button on the Maintenance page is pressed: two looks at /proc, 5 s apart.
# Program names only, never command lines (they can hold the RTSP password).

printf "Content-type: text/plain\r\n"
printf "Cache-Control: no-cache\r\n\r\n"

SECS=5
# Count the camera's internal messages meanwhile, on a queue nobody else reads
MSGS=/tmp/resources_msgs.$$
/tmp/sd/yi-hack-v5/bin/ipc_read -d -n 9 >/dev/null 2>$MSGS &
READER=$!
trap 'kill $READER 2>/dev/null; rm -f $MSGS' EXIT

snap()
{
    echo "== $1"
    cat /proc/stat /proc/[0-9]*/stat 2>/dev/null
}

{ snap 1; sleep $SECS; snap 2; } | awk '
    /^== / { n = $2; next }
    $1 == "cpu" { for (i = 2; i <= 9; i++) tot[n] += $i; idle[n] = $5; wait[n] = $6; next }
    /^[0-9]+ \(/ {
        pid = $1; a = index($0, "("); e = 0
        for (i = length($0); i > a; i--) if (substr($0, i, 1) == ")") { e = i; break }
        if (!e) next
        m = split(substr($0, e + 2), f, " ")
        if (n == 1) { old[pid] = f[12] + f[13]; start[pid] = f[20]; next }
        if (!(pid in old) || start[pid] != f[20]) next
        d = f[12] + f[13] - old[pid]
        name = substr($0, a + 1, e - a - 1)
        if (f[21] == 0) name = "[" name "]"
        if (f[1] == "D") { blocked++; who = who " " name }
        if (f[1] == "R") running++
        mem = f[22] * 4
        if (d > 0 || mem > 0) { r++; cpu[r] = d; kb[r] = mem; st[r] = f[1]; nm[r] = name; id[r] = pid }
    }
    END {
        t = tot[2] - tot[1]; if (t <= 0) t = 1
        printf "Processor busy: %d %%   waiting for storage: %d %%   idle: %d %%\n", \
            100 * (t - (idle[2] - idle[1]) - (wait[2] - wait[1])) / t, 100 * (wait[2] - wait[1]) / t, 100 * (idle[2] - idle[1]) / t
        printf "Programs running: %d   blocked (they raise the load without using the processor): %d%s\n\n", running, blocked, who
        printf "%6s %9s  %-5s %6s  %s\n", "CPU %", "Memory KB", "State", "PID", "Program"
        for (k = 1; k <= r && k <= 25; k++) {
            b = 0
            for (i = 1; i <= r; i++) if (!(i in done) && (!b || cpu[i] > cpu[b] || (cpu[i] == cpu[b] && kb[i] > kb[b]))) b = i
            done[b] = 1
            printf "%6.1f %9d  %-5s %6d  %s\n", 100 * cpu[b] / t, kb[b], st[b], id[b], nm[b]
        }
    }'

kill $READER 2>/dev/null
printf "\n"
awk '
    /^Parsing message/ { getline; n++; k = $9 " " $10; if (k == "7c 00") k = k " (motion start)"; if (k == "7d 00") k = k " (motion stop)"; c[k]++ }
    END { printf "Internal messages while measuring: %d\n", n; for (k in c) printf "%6d  type %s\n", c[k], k }' $MSGS

printf "\nLoad (1, 5, 15 min): %s\n" "$(cut -d' ' -f1-3 /proc/loadavg)"
grep -E '^(MemTotal|MemFree|Buffers|Cached|SwapTotal|SwapFree):' /proc/meminfo

SD=$(awk '$2 == "/tmp/sd" { split($4, o, ","); print $3 ", " (o[1] == "ro" ? "READ ONLY - settings cannot be saved, check the card" : "writable"); exit }' /proc/mounts)
printf "\nSD card: %s\n" "${SD:-not mounted}"

IPC2FILE="NOT running"; NOTIFY="NOT running"
for P in /proc/[0-9]*; do
    { read -r C < $P/comm; } 2>/dev/null || continue
    case "$C" in
        ipc2file) IPC2FILE="running" ;;
        onvif_notify_se) NOTIFY="running" ;;
    esac
done
MD=/tmp/onvif_notify_server
if [ -f $MD/motion_alarm ]; then NOW="yes"; else NOW="no"; fi
printf "\nMotion receiver (ipc2file): %s   motion sender (onvif_notify_server): %s\n" "$IPC2FILE" "$NOTIFY"
printf "Motion now: %s   last motion start or stop: %s\n" "$NOW" "$(ls -ld $MD 2>/dev/null | awk '{ print $6, $7, $8 }')"
printf "(the same time as the last restart means no motion since then)\nCamera time: %s\n" "$(date)"
