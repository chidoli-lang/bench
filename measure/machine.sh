#!/bin/sh
# Checks the machine before a measurement, on Linux as METHOD.md, "The machine", asks, and prints
# each condition with what was found. The status is 1 if one of them does not hold.
#   measure/machine.sh          all of them
#   measure/machine.sh still    those that must stay so during an attempt, without the load
# CORE and SAMPLER_CORE are the cores of the program and of the sampler. SYS and PROC are the
# directories of the system; the tests give others. The Mac needs none of these but TOOLS, the directory of counts_mac.c.
SYS=${SYS:-/sys} PROC=${PROC:-/proc} cpu=devices/system/cpu
status=0
condition() { # whether it holds, name, what was found
    if [ "$1" = 0 ]; then echo "ok   $2: $3"; else echo "BAD  $2: $3"; status=1; fi
}
same() { [ -n "$1" ] && [ "$1" = "$2" ]; echo $?; }
linux() {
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
}
# On the Mac nothing can be bound to a core. An attempt with a warning of heat is unsteady but goes on, so that is only
# asked before it.
mac() { # like the script
    condition "$(same "$(pmset -g batt | sed -n "s/^Now drawing from '\(.*\)'.*/\1/p")" "AC Power")" "mains power" "$(pmset -g batt | head -1)"
    low=$(pmset -g | awk '$1 == "lowpowermode" || $1 == "powermode" { print $2 }')
    condition "$(same "$low" 0)" "no mode that saves power" "${low:-not reported}"
    backup=$(tmutil status | sed -n 's/^ *Running = \([0-9]*\);.*/\1/p')
    condition "$(same "$backup" 0)" "no backup runs" "${backup:-not reported}"
    [ "$1" != still ] || return
    heat=$(pmset -g therm) || heat=""
    warned=$(echo "$heat" | awk '/^Note: No thermal warning level has been recorded/ { n++ } /Thermal.*Level *= *[0-9]+/ { n++; if ($NF + 0) high = 1 } END { print high || !n }')
    condition "$warned" "no warning of heat" "$(echo "$heat" | grep -i thermal | head -1)"
    pressure=$(notifyutil -g com.apple.system.thermalpressurelevel | awk '{ print $2 }')
    condition "$(same "$pressure" 0)" "no thermal pressure" "${pressure:-not reported}"
}
case $(uname -s) in
Darwin) mac "$1"; counts() { "$TOOLS/counts"; } ;;
*) linux; counts() { cat "$PROC/stat"; } ;;
esac
if [ "$1" != still ]; then
    most=$(sed -n 's/^load_percent \([0-9.]*\).*/\1/p' measure/limits.txt)
    first=$(counts) || first=""
    sleep "${WAIT:-5}" || exit 1
    second=$(counts) || second=""
    # user, at low priority, in the system, idle, waiting, and twice for interrupts
    load=$(for c in "$first" "$second"; do echo "$c" | head -1; done | awk -v most="$most" '
        $1 != "cpu" || !/^cpu( +[0-9]+)+ *$/ || NF < 8 { bad = 1 }
        { sign = NR == 1 ? -1 : 1; busy += sign * ($2 + $3 + $4 + $7 + $8); idle += sign * ($5 + $6) }
        END {
            if (bad || NR != 2 || most == "" || busy < 0 || idle < 0 || busy + idle <= 0) { print 1, "not known"; exit }
            printf "%d %.2f%% of all processors\n", (100 * busy > most * (busy + idle)), 100 * busy / (busy + idle) }')
    condition "${load%% *}" "no other load" "${load#* }"
fi
exit $status
