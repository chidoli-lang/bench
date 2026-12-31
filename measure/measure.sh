#!/bin/sh
# A whole measurement of speed and memory:
#   measure/measure.sh DIRECTORY SEED CORE SAMPLER_CORE     on Linux
#   measure/measure.sh DIRECTORY SEED                       on the Mac, which lets nobody choose a core
# DIRECTORY must not exist; its name has only letters, digits and ._/-. RUSTC, ZIG, ODIN and CHIDOLI are the compilers, as for programs/build.sh.
# In this order:
#   1. The source is a commit with a tag, without changes. All programs are built from it and pass
#      their tests (programs/test.sh). DIRECTORY gets copies of the programs, which are the ones that
#      run, and how they were built.
#   2. DIRECTORY gets what is known before the first run: commit, machine, limits, seeds, programs.
#   3. The machine rests for two minutes, and then its conditions hold.
#   4. The test of the machine, with a pause of 10 ms and, if it is refused, once more with 20 ms.
#   5. The cost of reading the clock (clock.sh).
#   6. Attempts, at most as many as limits.txt says, until one is steady. Attempt n has the seed SEED + n.
#   7. After a steady one, the share of the drawing function in `sprites` (drawing.sh).
# An attempt that is broken off ends the measurement, since its reason must be looked at first.
# Every directory of an attempt that was begun stays and is published.
# With REHEARSAL=1 every program runs once, no time of it is kept, and what is wrong with the source or
# the machine is only reported. It shows that a measurement would run through. REHEARSAL=quick leaves
# the tests of the programs and the rest out.
cd "$(dirname "$0")/.." || exit 1
mac=""
[ "$(uname -s)" != Darwin ] || mac=1
[ $# = "$([ "$mac" ] && echo 2 || echo 4)" ] || { echo "use: measure/measure.sh DIRECTORY SEED, and on Linux CORE SAMPLER_CORE" >&2; exit 2; }
D=$1 SEED=$2 CORE=${3:-any} SAMPLER_CORE=${4:-any}
# What the tests set is not for a measurement.
unset PROGRAMS ONLY ALONE SOURCE FAULT LIMIT ROUNDS MACHINE SYS PROC WAIT MADE
export CORE SAMPLER_CORE REHEARSAL
stop() { echo "$1" | tee -a "$D/end.txt" >&2; exit 1; }
must() { if [ "$REHEARSAL" ]; then echo "rehearsal: $1" >&2; else stop "$1"; fi; }
case $D in '' | -* | *[!A-Za-z0-9._/-]*) echo "another name for the directory, please" >&2; exit 2 ;; esac
case $SEED in '' | 0* | *[!0-9]* | ??????????*) echo "the seed is a number from 1 to 999999999" >&2; exit 2 ;; esac
attempts=$(sed -n 's/^attempts \([0-9]*\).*/\1/p' measure/limits.txt)
[ -n "$attempts" ] || exit 1
drawing_seed=$((SEED + attempts + 1))
mkdir -p out/measure && exec 9>>out/measure/lock || exit 1
measure/lock.sh || { echo "another measurement runs here" >&2; exit 1; }
changes=$(git status --porcelain 2>&1) || changes="this is no repository"
mkdir "$D" || exit 1
echo "measure/measure.sh $*" >"$D/command.txt"
[ -z "$changes" ] || must "the source is not that of a commit: $changes"
tag=$(git describe --exact-match --tags 2>/dev/null) || must "the commit has no tag"

# The Mac must not go to sleep as long as this script runs.
[ -z "$mac" ] || caffeinate -i -m -s -w $$ </dev/null >/dev/null 2>&1 9>&- &

mkdir "$D/builds" && measure/programs.sh >"$D/builds/programs.txt" || exit 1
for w in guarantees $(cut -d ' ' -f 1 "$D/builds/programs.txt" | uniq); do
    measure/clean.sh "$D/home" programs/build.sh "$w" >"$D/builds/$w.txt" 2>&1 || stop "not built: $w"
    # The tests are for exactly these files.
    [ "$w" = guarantees ] || sed "s|^|out/programs/$w/|" "out/programs/$w/names.txt" | xargs sha256sum >>"$D/builds/sums.txt" || stop "not written down: $w"
    [ "$w" != sprites ] || sed "s|.*|out/programs/$w/&.draw|" "out/programs/$w/names.txt" | xargs sha256sum >>"$D/builds/sums.txt" || stop "not written down: $w"
    [ "$REHEARSAL" = quick ] || measure/clean.sh "$D/home" programs/test.sh "$w" >"$D/builds/$w.tests.txt" 2>&1 || stop "the tests of $w fail"
    for f in versions commands; do
        [ ! -f "out/programs/$w/$f.txt" ] || cp "out/programs/$w/$f.txt" "$D/builds/$w.$f.txt" || stop "not copied: $w"
    done
done
measure/list.sh "$D/programs" "$D/builds/sums.txt" >"$D/list.txt" || stop "other programs than those to be measured"
measure/list.sh "$D/drawing_programs" "$D/builds/sums.txt" draw >"$D/drawing.txt" || stop "other programs than those to be measured"
TOOLS=$D/tools
mkdir "$TOOLS" || exit 1
# Each workload compiled the clock for itself, and it must be the same.
for f in measure bias; do
    cut -d ' ' -f 1 "$D/builds/programs.txt" | uniq | sed "s|.*|out/programs/&/parts/$f.o|" | xargs sha256sum >>"$D/builds/clock.txt" || stop "the object files of the clock are not all there"
done
[ "$(sed 's/ .*parts//' "$D/builds/clock.txt" | sort -u | wc -l)" -eq 2 ] || stop "the clock is not the same for all workloads"
measure/build.sh out/programs/sprites/parts >"$D/builds/measure.txt" 2>&1 || stop "the control is not built"
cp out/measure/control out/measure/sampler out/measure/start ${mac:+out/measure/counts} "$TOOLS/" || stop "the tools were not copied"
mkdir "$D/clock_tool" || exit 1
cp out/measure/clock "$D/clock_tool/" || stop "the tools were not copied"
find "$TOOLS" "$D/programs" -type f | LC_ALL=C sort | xargs sha256sum >"$D/executables.txt" || stop "the programs were not written down"
# No attempt uses these, so they are checked apart, and an attempt gets its verdict whatever happens to them.
find "$D/clock_tool" "$D/drawing_programs" "$D/drawing.txt" -type f | LC_ALL=C sort | xargs sha256sum >"$D/other_executables.txt" || stop "the programs were not written down"
[ "$REHEARSAL" ] || measure/sizes.sh "$D/list.txt" "$D/stripped" >"$D/sizes.txt" || stop "no sizes"
cp measure/limits.txt "$D/" || stop "the limits were not written"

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
export CLOCK TEMPERATURE TOOLS
{
    echo "commit $(git rev-parse HEAD 2>/dev/null) ${tag:-without a tag}"
    echo "date $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "kernel $(uname -srvm)"
    if [ "$mac" ]; then
        echo "system $(sw_vers -productVersion) $(sw_vers -buildVersion)"
        echo "processor $(sysctl -n machdep.cpu.brand_string), model $(sysctl -n hw.model), cores $(sysctl -n hw.perflevel0.logicalcpu) fast and $(sysctl -n hw.perflevel1.logicalcpu) others, memory $(sysctl -n hw.memsize) bytes"
        echo "the system chooses the cores; the share of each run on the fast ones, and the mean clock rate there, are estimated from what the system counts for the program"
        echo "clock rate and temperature during a run: not recorded without administrator rights"
        echo "slowed down by heat: the thermal warning of the whole system, as pmset -g therm has it; the thermal pressure, 0 nominal to 4, is recorded too"
    else
        sed -n 's/^model name[[:space:]]*: /processor /p' /proc/cpuinfo | head -1
        echo "microcode $(sed -n 's/^microcode[[:space:]]*: //p' /proc/cpuinfo | head -1)"
        echo "measured core $CORE, the sampler on core $SAMPLER_CORE"
        echo "clock rate: $CLOCK, kHz, an average of the kernel from counters, driver $(cat "${CLOCK%/*}/scaling_driver")"
        echo "temperature: $TEMPERATURE, k10temp $(cat "${TEMPERATURE%_input}_label"), thousandths of a degree Celsius, not exactly that of the chip"
        echo "slowed down by heat or a power limit: not reported by this system"
    fi
    echo "seed $SEED; the test of the machine has $SEED and attempt n has $SEED + n; the runs for the drawing function have $drawing_seed"
} >"$D/conditions.txt" || stop "the conditions were not written"
[ "$REHEARSAL" = quick ] || sleep 120
measure/machine.sh >"$D/machine.txt" 2>&1 || { cat "$D/machine.txt" >&2; must "the machine is not as it must be"; }

same() { sha256sum --quiet -c "$D/${1:-executables.txt}" >&2 || stop "a program was changed"; }
drawing() {
    same other_executables.txt
    measure/drawing.sh "$D/drawing" "$D/drawing.txt" "$drawing_seed" "$PAUSE" || stop "the share of the drawing function was not measured"
    same other_executables.txt
}
same
# What is wrong with the machine was reported above, so a rehearsal goes on.
[ -z "$REHEARSAL" ] || export MACHINE=true
reference=""
for PAUSE in 10 20; do
    measure/interference.sh "$D/interference_$PAUSE" "$SEED" "$PAUSE" || stop "the test of the machine did not run"
    read -r result reference _ <"$D/interference_$PAUSE/result.txt" || stop "the test of the machine has no result"
    [ "$result" != accepted ] || break
    reference=""
done
[ -n "$reference" ] || must "the sampler changes the times, so nothing is measured"
same other_executables.txt
measure/clock.sh "$D/clock" "$D/clock_tool/clock" "$PAUSE" || stop "the cost of the clock was not measured"
same other_executables.txt
same

if [ "$REHEARSAL" ]; then
    ROUNDS=1 measure/attempt.sh "$D/attempt_1" "$D/list.txt" $((SEED + 1)) "$PAUSE" || stop "the rehearsal was broken off"
    same
    drawing
    echo "rehearsal: all $(wc -l <"$D/list.txt" | tr -d ' ') programs as expected, no time kept"
    exit
fi
n=1
while [ $n -le "$attempts" ]; do
    measure/attempt.sh "$D/attempt_$n" "$D/list.txt" $((SEED + n)) "$PAUSE" || stop "attempt $n was broken off"
    same
    verdict=$(measure/evaluate.sh "$D/attempt_$n" "$D/list.txt" $((SEED + n)) "$reference") || stop "attempt $n has no figures"
    echo "attempt $n: $verdict" | tee -a "$D/end.txt"
    if [ "$verdict" = steady ]; then
        drawing
        exit
    fi
    n=$((n + 1))
done
stop "no attempt was steady"
