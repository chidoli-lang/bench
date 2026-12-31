#!/bin/sh
# A whole measurement of speed and memory, on Linux:
#   measure/measure.sh DIRECTORY SEED CORE SAMPLER_CORE
# DIRECTORY must not exist. The compilers are those of programs/build.sh. In this order:
#   1. The source is a commit with a tag, without changes, and all programs are built from it.
#   2. DIRECTORY gets what is known before the first run: commit, machine, limits, seeds, programs.
#   3. The conditions of the machine hold.
#   4. The test of the machine, with a pause of 10 ms and, if it is refused, once more with 20 ms.
#   5. Attempts, at most as many as limits.txt says, until one is steady. Attempt n has the seed SEED + n.
# An attempt that is broken off ends the measurement, since its reason must be looked at first.
# Every directory of an attempt that was begun stays and is published.
# With REHEARSAL=1 every program runs once, no time of it is kept, and points 1 and 3 are only
# reported. It shows that a measurement would run through.
cd "$(dirname "$0")/.." || exit 1
[ $# = 4 ] || { echo "use: measure/measure.sh DIRECTORY SEED CORE SAMPLER_CORE" >&2; exit 2; }
D=$1 SEED=$2 CORE=$3 SAMPLER_CORE=$4
WORKLOADS=${WORKLOADS:-spawn particles_columns maps maps_same_hash particles_lanes sprites orders_64 orders_4096}
export CORE SAMPLER_CORE WORKLOADS REHEARSAL
stop() { echo "$1" | tee -a "$D/end.txt" >&2; exit 1; }
must() { if [ "$REHEARSAL" ]; then echo "rehearsal: $1" >&2; else stop "$1"; fi; }
mkdir "$D" || exit 1
[ -z "$(git status --porcelain)" ] || must "the source was changed"
tag=$(git describe --exact-match --tags 2>/dev/null) || must "the commit has no tag"

measure/build.sh || stop "the control is not built"
for w in $WORKLOADS; do
    programs/build.sh "$w" >"$D/build_$w.txt" 2>&1 || stop "not built: $w"
done
measure/list.sh >"$D/list.txt" || stop "programs are missing"

CLOCK=/sys/devices/system/cpu/cpu$CORE/cpufreq/cpuinfo_avg_freq TEMPERATURE=""
for d in /sys/class/hwmon/*; do
    [ "$(cat "$d/name")" != k10temp ] || TEMPERATURE=$d/temp1_input
done
[ -r "$CLOCK" ] && [ -r "$TEMPERATURE" ] || stop "a sensor is missing"
export CLOCK TEMPERATURE
{
    echo "commit $(git rev-parse HEAD) ${tag:-without a tag}"
    echo "date $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "kernel $(uname -srvm)"
    sed -n 's/^model name[[:space:]]*: /processor /p' /proc/cpuinfo | head -1
    echo "microcode $(sed -n 's/^microcode[[:space:]]*: //p' /proc/cpuinfo | head -1)"
    echo "measured core $CORE, the sampler on core $SAMPLER_CORE"
    echo "clock rate: $CLOCK, kHz, an average of the kernel from counters, driver $(cat "${CLOCK%/*}/scaling_driver")"
    echo "temperature: $TEMPERATURE, k10temp $(cat "${TEMPERATURE%_input}_label"), thousandths of a degree Celsius, not exactly that of the chip"
    echo "slowed down by heat or a power limit: not reported by this system"
    echo "seed $SEED; the test of the machine has $SEED and attempt n has $SEED + n"
} >"$D/conditions.txt" || stop "the conditions were not written"
cp measure/limits.txt "$D/" || stop "the limits were not written"
cut -d ' ' -f 3 "$D/list.txt" | xargs sha256sum out/measure/control out/measure/sampler out/measure/start >"$D/executables.txt" || stop "the programs were not written down"
measure/machine.sh >"$D/machine.txt" 2>&1 || { cat "$D/machine.txt" >&2; must "the machine is not as it must be"; }

reference=""
for PAUSE in 10 20; do
    measure/interference.sh "$D/interference_$PAUSE" "$SEED" "$PAUSE" || stop "the test of the machine did not run"
    read -r result reference _ <"$D/interference_$PAUSE/result.txt" || stop "the test of the machine has no result"
    [ "$result" != accepted ] || break
    reference=""
done
[ -n "$reference" ] || must "the sampler changes the times, so nothing is measured"

if [ "$REHEARSAL" ]; then
    ROUNDS=1 MACHINE=true measure/attempt.sh "$D/attempt_1" "$D/list.txt" $((SEED + 1)) "$PAUSE" || exit 1
    echo "rehearsal: all $(wc -l <"$D/list.txt" | tr -d ' ') programs as expected, no time kept"
    exit
fi
attempts=$(sed -n 's/^attempts \([0-9]*\).*/\1/p' measure/limits.txt)
n=1
while [ $n -le "$attempts" ]; do
    measure/attempt.sh "$D/attempt_$n" "$D/list.txt" $((SEED + n)) "$PAUSE" || stop "attempt $n was broken off"
    verdict=$(measure/evaluate.sh "$D/attempt_$n" "$reference") || stop "attempt $n has no figures"
    echo "attempt $n: $verdict" | tee -a "$D/end.txt"
    [ "$verdict" != steady ] || exit 0
    n=$((n + 1))
done
stop "no attempt was steady"
