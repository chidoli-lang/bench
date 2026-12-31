# Read by measure.sh and control_runs.sh, which have the function stop, CORE, and in mac something on the Mac:
# sets CLOCK and TEMPERATURE to the files of the system for run.sh, or to "-" on the Mac.
# shellcheck shell=sh disable=SC2034,SC2154
if [ "$mac" ]; then
    CLOCK=- TEMPERATURE=-
else
    CLOCK=/sys/devices/system/cpu/cpu$CORE/cpufreq/cpuinfo_avg_freq TEMPERATURE=""
    for d in /sys/class/hwmon/*; do
        [ "$(cat "$d/name")" != k10temp ] || TEMPERATURE=$d/temp1_input
    done
    [ -r "$CLOCK" ] || stop "the clock rate of core $CORE is not reported"
    [ -r "$TEMPERATURE" ] || stop "the temperature is not reported"
fi
