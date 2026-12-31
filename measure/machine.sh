#!/bin/sh
# Checks the Linux machine as METHOD.md, "The machine", asks before a measurement, and prints
# each condition with what was found. The status is 1 if one of them does not hold.
#   measure/machine.sh          all of them
#   measure/machine.sh still    those that must stay so during an attempt, without the load
# CORE and SAMPLER_CORE are the cores of the program and of the sampler. SYS and PROC are the
# directories of the system; the tests give others.
SYS=${SYS:-/sys} PROC=${PROC:-/proc} cpu=devices/system/cpu
status=0
condition() { # whether it holds, name, what was found
    if [ "$1" = 0 ]; then echo "ok   $2: $3"; else echo "BAD  $2: $3"; status=1; fi
}
same() { [ -n "$1" ] && [ "$1" = "$2" ]; echo $?; }
# Each is one number, not a list such as 1,2, which taskset takes as well.
case $CORE/$SAMPLER_CORE in *[!0-9/]* | /* | */ | 0?*/* | */0?*) wrong=1 ;; *) wrong=0 ;; esac
condition $wrong "one core for each" "$CORE and $SAMPLER_CORE"
if [ -e "$SYS/$cpu/cpu$SAMPLER_CORE" ]; then there=0; else there=1; fi
condition "$there" "the core of the sampler is there" "$SAMPLER_CORE"
mains=""
for d in "$SYS"/class/power_supply/*; do
    [ "$(cat "$d/type" 2>/dev/null)" != Mains ] || mains=$(cat "$d/online")
done
condition "$(same "$mains" 1)" "mains power" "${mains:-not reported}"
profile=$(cat "$SYS/firmware/acpi/platform_profile" 2>/dev/null)
condition "$(same "$profile" performance)" "performance profile" "${profile:-not reported}"
governor=$(cat "$SYS/$cpu/cpu$CORE/cpufreq/scaling_governor" 2>/dev/null)
condition "$(same "$governor" performance)" "governor of the measured core" "${governor:-not reported}"
# The fast cores are those with the highest rate that the system gives for any of them.
highest=$(cat "$SYS/$cpu"/cpu[0-9]*/cpufreq/cpuinfo_max_freq 2>/dev/null | sort -n | tail -1)
own=$(cat "$SYS/$cpu/cpu$CORE/cpufreq/cpuinfo_max_freq" 2>/dev/null)
condition "$(same "$own" "$highest")" "a fast core is measured" "core $CORE, ${own:-not reported} of ${highest:-not reported} kHz"
siblings=$(cat "$SYS/$cpu/cpu$CORE/topology/thread_siblings_list" 2>/dev/null)
other=$(echo "$siblings" | tr , '\n' | awk -F - -v c="$SAMPLER_CORE" 'NF && c != "" { n++; if (c + 0 >= $1 + 0 && c + 0 <= $NF + 0) same = 1 } END { print same || !n }')
condition "$other" "the sampler has another core" "$SAMPLER_CORE, and the measured one is ${siblings:-not reported}"
for unit in apt-daily.timer apt-daily-upgrade.timer apt-daily.service apt-daily-upgrade.service unattended-upgrades.service snapd.service fwupd-refresh.timer; do
    state=$(systemctl is-active "$unit" 2>/dev/null)
    case $state in inactive | failed) stopped=0 ;; *) stopped=1 ;; esac
    condition $stopped "automatic updates, $unit" "${state:-not reported}"
done
if [ "$1" != still ]; then
    most=$(sed -n 's/^load_percent \([0-9.]*\).*/\1/p' measure/limits.txt)
    { read -r _ u1 n1 s1 i1 w1 q1 t1 _ <"$PROC/stat" && sleep "${WAIT:-5}" && read -r _ u2 n2 s2 i2 w2 q2 t2 _ <"$PROC/stat"; } || exit 1
    load=$(awk -v most="$most" -v busy=$((u2 - u1 + n2 - n1 + s2 - s1 + q2 - q1 + t2 - t1)) -v idle=$((i2 - i1 + w2 - w1)) 'BEGIN {
        if (most == "" || busy < 0 || idle < 0 || busy + idle <= 0) { print 1, "not known"; exit }
        printf "%d %.2f%% of all processors\n", (100 * busy > most * (busy + idle)), 100 * busy / (busy + idle) }')
    condition "${load%% *}" "no other load" "${load#* }"
fi
exit $status
