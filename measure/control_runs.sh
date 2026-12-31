#!/bin/sh
# What the limits of METHOD.md are settled with: the control in place of every program, in attempts of the same form.
#   measure/control_runs.sh DIRECTORY SEED CORE SAMPLER_CORE     on Linux
#   measure/control_runs.sh DIRECTORY SEED                       on the Mac
# No program of a workload is built or run here. DIRECTORY must not exist. In this order:
#   1. The tools are built, the machine rests for 120 seconds and is checked.
#   2. The test of the machine: interference.sh, with a pause of 10 ms.
#   3. Two attempts of ten rounds with 59 copies of the control beside the control itself, all the same
#      executable, with a rest of 120 seconds between them. So two "programs" that are told apart are an error.
#   4. The control of the builds, 30 times, with a pause of 5 seconds before each.
# DIRECTORY/report.txt has the farthest value of each kind, by control_runs.awk. No limit stops this script; the
# verdicts are in attempt_1 and attempt_2. A run that is not valid or a change of the machine stops it.
# With QUICK, to test it, there are one copy, no rests and three builds, and the machine is not checked.
cd "$(dirname "$0")/.." || exit 1
mac=""
[ "$(uname -s)" != Darwin ] || mac=1
[ $# = "$([ "$mac" ] && echo 2 || echo 4)" ] || { echo "use: measure/control_runs.sh DIRECTORY SEED, and on Linux CORE SAMPLER_CORE" >&2; exit 2; }
D=$1 SEED=$2 CORE=${3:-any} SAMPLER_CORE=${4:-any}
unset PROGRAMS ONLY ALONE SOURCE FAULT LIMIT ROUNDS MACHINE SYS PROC WAIT MADE REHEARSAL
export CORE SAMPLER_CORE
stop() { echo "$1" | tee -a "$D/end.txt" >&2; exit 1; }
rest() { [ "$QUICK" ] || sleep "$1"; }
case $D in *[!A-Za-z0-9._/-]* | -* | "") echo "another name for the directory, please: $D" >&2; exit 2 ;; esac
mkdir -p out/measure && exec 9>>out/measure/lock || exit 1
measure/lock.sh || { echo "another measurement runs here" >&2; exit 1; }
mkdir "$D" "$D/tools" "$D/homes" || exit 1
[ -z "$mac" ] || caffeinate -i -m -s -w $$ </dev/null >/dev/null 2>&1 9>&- &
[ "$QUICK" ] && copies=1 builds=3 || copies=59 builds=30
[ -z "$QUICK" ] || export MACHINE=true

{ measure/build.sh && "${CC:-cc}" -std=c17 -O2 measure/timed.c -o "$D/timed"; } >"$D/build.txt" 2>&1 || stop "the tools are not built"
TOOLS=$D/tools
cp out/measure/control out/measure/sampler out/measure/start ${mac:+out/measure/counts} "$TOOLS/" || stop "the tools were not copied"
# shellcheck source=measure/sensors.sh
. measure/sensors.sh
export CLOCK TEMPERATURE TOOLS
CONTROL=$(sed -n 's/^CONTROL=//p' measure/test.sh)
awk -v copies="$copies" -v file="$TOOLS/control" -v sum="$CONTROL" 'BEGIN { for (i = 1; i <= copies; i++) printf "copies copy%02d-both %s %s\n", i, file, sum }' >"$D/list.txt" || stop "no list"
{
    echo "commit $(git rev-parse HEAD 2>/dev/null)"
    git status --porcelain 2>&1
    echo "date $(date -u +%Y-%m-%dT%H:%M:%SZ), kernel $(uname -srm), seed $SEED, cores $CORE $SAMPLER_CORE"
} >"$D/conditions.txt" || stop "the conditions were not written"
rest 120
# Something short may run just then, so the machine is asked again for ten minutes. The earlier answers stay.
tries=0
until ${MACHINE:-measure/machine.sh} >"$D/machine_now.txt" 2>&1; do
    cat "$D/machine_now.txt" >>"$D/machine.txt"
    [ $((tries += 1)) -lt 20 ] || { cat "$D/machine_now.txt" >&2; stop "the machine is not as it must be"; }
    sleep 25
done
cat "$D/machine_now.txt" >>"$D/machine.txt"

measure/interference.sh "$D/interference" "$SEED" 10 || stop "the test of the machine did not run"
read -r result reference without <"$D/interference/result.txt" || stop "the test of the machine has no result"
echo "test of the machine: $result, with the sampler $reference, without it $without" >"$D/report.txt"
for n in 1 2; do
    [ $n = 1 ] || rest 120
    measure/attempt.sh "$D/attempt_$n" "$D/list.txt" $((SEED + n)) 10 || stop "attempt $n was broken off"
    MADE=1 measure/evaluate.sh "$D/attempt_$n" "$D/list.txt" $((SEED + n)) "$reference" >/dev/null || stop "attempt $n has no figures"
    echo "attempt $n:" >>"$D/report.txt"
    set --
    [ -z "$mac" ] || set -- "$D/attempt_$n/cores.txt"
    awk -v reference="$reference" -f measure/control_runs.awk "$D/attempt_$n/runs.txt" "$@" >>"$D/report.txt" || stop "attempt $n has no report"
done
# clean.sh asks for all compilers, and only this one is needed.
CLANG=${CC:-cc} CLANGXX=${CC:-cc} GCC=${CC:-cc} GXX=${CC:-cc} RUSTC=${CC:-cc} ZIG=${CC:-cc} ODIN=${CC:-cc} CHIDOLI=${CC:-cc}
export CLANG CLANGXX GCC GXX RUSTC ZIG ODIN CHIDOLI
i=0
while [ $i -lt "$builds" ]; do
    i=$((i + 1))
    rest 5
    mkdir "$D/homes/$i" || exit 1
    measure/clean.sh "$PWD/$D/homes/$i" "$D/timed" "$D/result" "${CC:-cc}" -std=c17 -O3 -DCAPACITY=64 -c reference/orders.c -o "$D/control.o" >"$D/messages.txt" 2>&1 && read -r status time <"$D/result" && [ "$status" = 0 ] || stop "the control of the builds is not built"
    echo "$time"
done >"$D/builds.txt" || exit 1
${MACHINE:-measure/machine.sh still} >>"$D/machine.txt" 2>&1 || stop "the machine was changed"
# Ten builds one after the other are as many as an attempt has.
awk '{ v = $1; t[NR] = v }
    END {
        for (i = 1; i <= NR; i += 10) {
            low = high = t[i]
            for (j = i; j < i + 10 && j <= NR; j++) { if (t[j] < low) low = t[j]; if (t[j] > high) high = t[j] }
            printf "control_build_percent: builds %d to %d, the slowest %.2f%% more than the fastest\n", i, j - 1, 100 * (high - low) / low
        }
    }' "$D/builds.txt" >>"$D/report.txt" || stop "no report"
cat "$D/report.txt"
