#!/bin/sh
# What the limits of METHOD.md are settled with: the control in place of every program, in attempts of the same form.
#   measure/control_runs.sh DIRECTORY SEED CORE SAMPLER_CORE     on Linux
#   measure/control_runs.sh DIRECTORY SEED                       on the Mac
# No program of a workload is built or run here. DIRECTORY must not exist. In this order:
#   1. The tools are built, the machine rests for 120 seconds and is checked.
#   2. The test of the machine: interference.sh, with a pause of 10 ms. It and each attempt begin with the warm-up of warm_up.sh.
#   3. Two attempts of ten rounds with 59 copies of the control beside the control itself, all the same
#      executable, with a rest of 120 seconds between them. So two "programs" that are told apart are an error.
#   4. The control of the builds, three times eleven, with a pause of 5 seconds before each. The first of each eleven does
#      not count, as in compile.sh.
# DIRECTORY/report.txt has the farthest value of each kind, by control_runs.awk. It is there only if all went well. No limit stops this script; the
# verdicts are in attempt_1 and attempt_2. A run that is not valid or a change of the machine stops it.
# With QUICK, to test it, there are two copies, no rests, a warm-up of a second and eleven builds, and the machine is not checked.
cd "$(dirname "$0")/.." || exit 1
mac=""
[ "$(uname -s)" != Darwin ] || mac=1
[ $# = "$([ "$mac" ] && echo 2 || echo 4)" ] || { echo "use: measure/control_runs.sh DIRECTORY SEED, and on Linux CORE SAMPLER_CORE" >&2; exit 2; }
D=$1 SEED=$2 CORE=${3:-any} SAMPLER_CORE=${4:-any}
unset PROGRAMS ONLY ALONE SOURCE FAULT LIMIT ROUNDS WARM_UP MACHINE SYS PROC WAIT MADE REHEARSAL
export CORE SAMPLER_CORE
stop() { echo "$1" | tee -a "$D/end.txt" >&2; exit 1; }
rest() { [ "$QUICK" ] || sleep "$1" || stop "a rest was cut short"; }
case $D in *[!A-Za-z0-9._/-]* | -* | "") echo "another name for the directory, please: $D" >&2; exit 2 ;; esac
mkdir -p out/measure && exec 9>>out/measure/lock || exit 1
measure/lock.sh || { echo "another measurement runs here" >&2; exit 1; }
mkdir "$D" && D=$(cd "$D" && pwd) && mkdir "$D/tools" "$D/homes" || exit 1
case $D in *[!A-Za-z0-9._/-]*) echo "another place for the directory, please: $D" >&2; exit 2 ;; esac
report() { "$@" >>"$D/report.part" || stop "the report was not written"; }
[ -z "$mac" ] || caffeinate -i -m -s -w $$ </dev/null >/dev/null 2>&1 9>&- &
[ "$QUICK" ] && copies=2 builds=11 || copies=59 builds=33
[ -z "$QUICK" ] || export MACHINE=true WARM_UP=1

{ measure/build.sh && "${CC:-cc}" -std=c17 -O2 measure/timed.c -o "$D/timed"; } >"$D/build.txt" 2>&1 || stop "the tools are not built"
TOOLS=$D/tools
cp out/measure/control out/measure/sampler out/measure/start ${mac:+out/measure/counts} "$TOOLS/" || stop "the tools were not copied"
# shellcheck source=measure/sensors.sh
. measure/sensors.sh
export CLOCK TEMPERATURE TOOLS
times=$(sed -n 's/^rounds \([0-9]*\).*/\1/p' measure/limits.txt)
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
    rest 25
done
cat "$D/machine_now.txt" >>"$D/machine.txt"

measure/interference.sh "$D/interference" "$SEED" 10 || stop "the test of the machine did not run"
read -r result reference without <"$D/interference/result.txt" || stop "the test of the machine has no result"
report echo "test of the machine: $result, with the sampler $reference, without it $without"
for n in 1 2; do
    [ $n = 1 ] || rest 120
    measure/attempt.sh "$D/attempt_$n" "$D/list.txt" $((SEED + n)) 10 || stop "attempt $n was broken off"
    MADE=1 measure/evaluate.sh "$D/attempt_$n" "$D/list.txt" $((SEED + n)) "$reference" >/dev/null || stop "attempt $n has no figures"
    report echo "attempt $n:"
    set --
    [ -z "$mac" ] || set -- "$D/attempt_$n/cores.txt"
    report awk -v on="$(uname -s)" -v reference="$reference" -v copies="$copies" -v times="$times" -f measure/control_runs.awk "$D/attempt_$n/runs.txt" "$@"
done
# clean.sh asks for all compilers, and only this one is needed.
CLANG=${CC:-cc} CLANGXX=${CC:-cc} GCC=${CC:-cc} GXX=${CC:-cc} RUSTC=${CC:-cc} ZIG=${CC:-cc} ODIN=${CC:-cc} CHIDOLI=${CC:-cc}
export CLANG CLANGXX GCC GXX RUSTC ZIG ODIN CHIDOLI
i=0
while [ $i -lt "$builds" ]; do
    i=$((i + 1))
    rest 5
    ${MACHINE:-measure/machine.sh still} >>"$D/machine.txt" 2>&1 || stop "the machine was changed"
    mkdir "$D/homes/$i" || exit 1
    measure/clean.sh "$D/homes/$i" "$D/timed" "$D/result" "${CC:-cc}" -std=c17 -O3 -DCAPACITY=64 -c reference/orders.c -o "$D/homes/$i/control.o" >"$D/messages.txt" 2>&1 && read -r status time <"$D/result" && [ "$status" = 0 ] && [ -s "$D/homes/$i/control.o" ] || stop "the control of the builds is not built"
    echo "$time" || stop "not written down"
done >"$D/builds.txt" || exit 1
${MACHINE:-measure/machine.sh still} >>"$D/machine.txt" 2>&1 || stop "the machine was changed"
report awk -v builds="$builds" -v part=2 -f measure/control_runs.awk "$D/builds.txt"
mv "$D/report.part" "$D/report.txt" && cat "$D/report.txt"
