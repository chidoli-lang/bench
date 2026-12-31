#!/bin/sh
# Tests the scripts of the measurement without measuring a program: with data made here, whose
# figures are known, and with the control in place of the programs.
#   1. order.awk: every program once in each round, the same order for the same seed with every awk.
#   2. figures.sh and evaluate.sh: known figures, and each limit just kept and just broken.
#      An attempt with damaged data has no verdict.
#   3. interference.awk: a difference of just 1% and a little more. machine.sh: a system made here that fits, and the same with one thing wrong at a time.
#   4. On Linux run.sh, attempt.sh and interference.sh, also with programs that are wrong.
# The data stay in out/measure/scripts.
# fail ends this script, so A && B || fail is what it looks like, and the made scripts expand their own.
# shellcheck disable=SC2015,SC2016
cd "$(dirname "$0")/.." || exit 1
T=out/measure/scripts/$$
mkdir -p $T || exit 1
measure/build.sh >$T/build.txt 2>&1 || { cat $T/build.txt >&2; exit 1; }
fail() { echo "$1" >&2; exit 1; }
CONTROL=$(sed -n 's/^CONTROL=//p' measure/test.sh)

for i in 1 2 3 4 5 6 7; do echo "w p$i"; done >$T/list
order() { awk -v seed="$1" -v rounds=10 -f measure/order.awk $T/list; }
order 5 >$T/order || fail "order.awk ends with an error"
[ "$(cut -d ' ' -f 2- $T/order | LC_ALL=C sort | uniq -c | awk '{ print $1 }' | uniq | tr '\n' ' ')" = "10 " ] || fail "order.awk: not every program ten times"
[ "$(LC_ALL=C sort $T/order | uniq | wc -l | tr -d ' ')" = 70 ] || fail "order.awk: a program twice in a round"
[ "$(cksum <$T/order | cut -d ' ' -f 1)" = "807387469" ] || fail "order.awk: another order: $(cksum <$T/order)"
[ "$(awk '{ o[$1] = o[$1] $3 } END { for (r in o) print o[r] }' $T/order | sort -u | wc -l | tr -d ' ')" -ge 9 ] || fail "order.awk: the rounds have the same order"
# In 7,000 rounds each program is in each place about 1,000 times.
awk -v seed=77 -v rounds=7000 -f measure/order.awk $T/list | awk '
    { n[(NR - 1) % 7, $3]++ }
    END { for (k in n) { c++; if (n[k] < 870 || n[k] > 1130) bad = 1 } exit bad || c != 49 }' || fail "order.awk: some places are too frequent"
for seed in 0 "" x 2147483647 21474836470; do ! order "$seed" >/dev/null || fail "order.awk takes the seed '$seed'"; done

# An attempt with ten rounds. In round r the measured frames of a program take its base + 100 * r +
# each of 0 to 999 once, so the median is base + 100 * r + 499.5 and the 99th percentile base +
# 100 * r + 989. The frames before take much longer.
made() { # directory, awk code that changes base, rate, memory or samples for a program p in round r
    mkdir "$1" && for r in 1 2 3 4 5 6 7 8 9 10; do
        mkdir "$1/r$r" || return 1
        for p in control w.a-checked w.b-checked w.c-checked w.d-both w.e-practical; do
            [ $p = control ] && checksum=$CONTROL || checksum=7
            [ $p = control ] || echo "$r w ${p#w.} none 7" >>"$1/order.txt"
            awk -v p="$p" -v checksum="$checksum" -v r=$r -v f="$1/r$r/$p" "BEGIN {
                base = p ~ /control/ ? 800000 : p ~ /b-/ ? 1060000 : p ~ /c-/ ? 1049000 : p ~ /d-/ ? 1200000 : 1000000
                rate = 5000000; memory = 4096; samples = 50
                $2
                at = 9007200000000000
                printf \"\" >(f \".samples\")
                for (i = 1; i <= 1050; i++) {
                    time = i <= 50 ? 9000000 : base + 100 * r + (i * 387) % 1000
                    printf \"%.0f %d\\n\", at, time >(f \".frames\")
                    if (i > 50 && i % 20 == 0 && samples-- > 0) printf \"%.0f %.0f %s %d\\n\", at + 5, at + 9, (rate == \"-\" ? rate : rate + i), 60000 + r >(f \".samples\")
                    else if (i <= 50) printf \"%.0f %.0f 1 1\\n\", at + 5, at + 9 >(f \".samples\")
                    at += time + 10
                }
                print checksum \"\" >(f \".frames\")
                print 0, memory * r >(f \".end\")
            }" || return 1
        done
    done
    sed -n 's/^1 //p' "$1/order.txt" >"$1.list"
}
evaluated() { # name, awk code, what verdict.txt must be
    made "$T/$1" "$2" || fail "$1: not made"
    got=$(measure/evaluate.sh "$T/$1" "$T/$1.list" 801049.5 2>&1) || fail "$1: $got"
    [ "$got" = "$3" ] || fail "$1: the verdict is $got"
}
line() { grep -Fqx -- "$3" "$T/$1/$2" || fail "$1: $2 has no line '$3': $(cat "$T/$1/$2")"; }
evaluated right "" steady
line right programs.txt "w a-checked | 1001049.5 1000599.5 1001499.5 | 1001539 1001089 1001989 | 22528 4096 40960 | 5000550 5000060 5001040 | 60005.5 60001 60010"
line right pairs.txt "checked w told apart: a-checked b-checked"
line right pairs.txt "checked w not told apart: a-checked c-checked"
line right pairs.txt "checked w told apart: a-checked d-both"
line right pairs.txt "practical w told apart: e-practical d-both"
[ "$(grep -vc '^#' "$T/right/pairs.txt")" = 7 ] || fail "right: other pairs: $(cat "$T/right/pairs.txt")"
evaluated one_round 'if (p ~ /d-/ && r == 3) base = 900000' steady
line one_round pairs.txt "checked w not told apart: a-checked d-both"
evaluated control_kept 'if (p == "control" && r == 4) base = 800000 * 1.0295' steady
evaluated control_slow 'if (p == "control" && r == 4) base = 800000 * 1.0305' "unsteady
  control: the median of round 4 is too far from the reference"
evaluated control_fast 'if (p == "control" && r == 9) base = 800000 * 0.9695' "unsteady
  control: the median of round 9 is too far from the reference"
evaluated clock_kept 'if (p ~ /a-/ && r == 2) rate = 4755000' steady
evaluated clock_low 'if (p ~ /a-/ && r == 2) rate = 4745000; if (p ~ /control/ && r == 1) rate = 4000000' "unsteady
  control control: the clock rate of round 1 is too low
  w a-checked: the clock rate of round 2 is too low"
evaluated samples_kept 'if (p ~ /b-/) samples = r == 5 ? 4 : 5' steady
evaluated samples_few 'if (p ~ /b-/) samples = r > 8 ? 4 : 5' "unsteady
  w b-checked: the clock rate of only 8 runs was recorded"
none="unsteady"
for p in "control control" "w a-checked" "w b-checked" "w c-checked" "w d-both" "w e-practical"; do
    none="$none
  $p: the clock rate of only 0 runs was recorded"
done
evaluated no_clock 'rate = "-"' "$none"
# One thing wrong in the data of an attempt that was right.
damaged() { # what must be said, file, sed script for it
    d=$T/damaged_$((damages += 1))
    cp -R $T/right "$d" && sed "$3" "$T/right/$2" >"$d/$2" || fail "not damaged: $2"
    if cmp -s "$T/right/$2" "$d/$2"; then fail "nothing changed in $2"; fi
    if got=$(measure/evaluate.sh "$d" $T/right.list 801049.5 2>&1); then fail "taken: $3 in $2"; fi
    case $got in *"$1"*) ;; *) fail "another reason: $got" ;; esac
}
damages=0
damaged "not every program of the list ran once in each round" order.txt 5d
damaged "not every program of the list ran once in each round" order.txt 's/^7 w a-checked/7 w b-checked/'
damaged "w.a-checked: status 137" r3/w.a-checked.end 's/^0/137/'
damaged "w.a-checked: no memory" r3/w.a-checked.end 's/ .*//'
damaged "w.d-both: the output is not" r10/w.d-both.frames 700d
damaged "control: the output is not" r2/control.frames '$s/.$/0/'
damaged "w.d-both: no samples" r10/w.d-both.samples '60s/ .*//'
if measure/evaluate.sh $T/right $T/right.list 0 >/dev/null 2>&1; then fail "a reference of 0 is taken"; fi

# The map of Chidoli is in both tables of maps.
awk '$2 == "w" { next } { print }' $T/right/runs.txt >$T/maps.txt
for r in 1 2 3 4 5 6 7 8 9 10; do
    echo "$r maps chidoli_clang-both 200 300 4096 9 5 5 5 6 6 6"
    echo "$r maps rust-checked 100 300 4096 9 5 5 5 6 6 6"
    echo "$r maps_same_hash c_clang-checked 150 300 4096 9 5 5 5 6 6 6"
    echo "$r maps_same_hash c_gcc-practical 300 300 4096 9 5 5 5 6 6 6"
done >>$T/maps.txt
mkdir $T/maps && awk -v reference=801049.5 -v D=$T/maps -f measure/evaluate.awk measure/limits.txt $T/maps.txt || fail "the maps have no figures"
[ "$(sed 1d $T/maps/pairs.txt | LC_ALL=C sort)" = "checked maps told apart: rust-checked chidoli_clang-both
checked maps_same_hash told apart: c_clang-checked chidoli_clang-both
practical maps_same_hash told apart: chidoli_clang-both c_gcc-practical" ] || fail "other pairs of the maps: $(cat $T/maps/pairs.txt)"

# The test of the machine: with the sampler 1000 in the middle, without it 1010, just 1%.
interference() { # what comes out, the middle with and without
    awk -v a="$2" -v b="$3" 'BEGIN { for (i = 1; i <= 10; i++) { print "with", a + (i < 5 ? -90 * i : i > 6 ? 900 * i : i == 5 ? -4 : 4); print "without", b + (i < 5 ? -90 * i : i > 6 ? 900 * i : i == 5 ? -4 : 4) } }' >$T/medians
    got=$(awk -f measure/interference.awk measure/limits.txt $T/medians)
    [ "$got" = "$1 $2 $3" ] || fail "interference.awk: $got and must be $1 $2 $3"
}
interference accepted 1000 1010
interference accepted 1010 1000
interference refused 1000 1010.5
interference refused 1010.5 1000
if sed 1d $T/medians | awk -f measure/interference.awk measure/limits.txt - >/dev/null; then fail "interference.awk takes nine runs"; fi

# A system with four fast and four slow threads, where 0 and 4 are one core.
# shellcheck disable=SC2016 # the script expands it.
mkdir -p $T/bin && printf '#!/bin/sh\ncat "$FAKE/units/$2"\n' >$T/bin/systemctl && chmod +x $T/bin/systemctl
system() { # directory
    mkdir -p "$1/sys/class/power_supply/A" "$1/sys/class/power_supply/B" "$1/sys/firmware/acpi" "$1/proc" "$1/units"
    echo Mains >"$1/sys/class/power_supply/A/type"; echo 1 >"$1/sys/class/power_supply/A/online"
    echo Battery >"$1/sys/class/power_supply/B/type"
    echo performance >"$1/sys/firmware/acpi/platform_profile"
    for c in 0 1 2 3 4 5 6 7; do
        d=$1/sys/devices/system/cpu/cpu$c
        mkdir -p "$d/cpufreq" "$d/topology"
        echo performance >"$d/cpufreq/scaling_governor"
        case $c in 0 | 2 | 4 | 6) echo 5000000 ;; *) echo 3500000 ;; esac >"$d/cpufreq/cpuinfo_max_freq"
        echo "$((c % 4)),$((c % 4 + 4))" >"$d/topology/thread_siblings_list"
    done
    for u in apt-daily.timer apt-daily-upgrade.timer apt-daily.service apt-daily-upgrade.service unattended-upgrades.service snapd.service fwupd-refresh.timer; do echo inactive >"$1/units/$u"; done
    echo "cpu 10 20 30 1000 5 6 7 0" >"$1/proc/stat"
}
machine() { # directory, cores, argument
    FAKE=$1 SYS=$1/sys PROC=$1/proc CORE=${2% *} SAMPLER_CORE=${2#* } PATH=$PWD/$T/bin:$PATH measure/machine.sh "$3"
}
# While machine.sh waits, its processors do as much as is said here, of 1,000.
# shellcheck disable=SC2016
printf '#!/bin/sh\ncp "$FAKE/proc/later" "$FAKE/proc/stat"\n' >$T/bin/sleep && chmod +x $T/bin/sleep
later() { echo "cpu 10 20 30 1000 5 6 7 0" >"$1/proc/stat"; echo "cpu $((10 + $2)) 20 30 $((2000 - $2)) 5 6 7 0" >"$1/proc/later"; }
system $T/fits
later $T/fits 20
got=$(machine $T/fits "2 1") || fail "machine.sh refuses a system that fits: $got"
wrong() { # what must be the only bad line, cores, file, new content
    n=$((n + 1))
    system "$T/wrong$n"
    [ -z "$3" ] || echo "$4" >"$T/wrong$n/$3"
    if got=$(machine "$T/wrong$n" "$2" still); then fail "machine.sh takes: $1"; fi
    [ "$(echo "$got" | grep -v '^ok ' | head -1)" = "BAD  $1" ] || fail "machine.sh: $got"
}
n=0
wrong "mains power: 0" "2 1" sys/class/power_supply/A/online 0
wrong "performance profile: balanced" "2 1" sys/firmware/acpi/platform_profile balanced
wrong "governor of the measured core: powersave" "2 1" sys/devices/system/cpu/cpu2/cpufreq/scaling_governor powersave
wrong "a fast core is measured: core 1, 3500000 of 5000000 kHz" "1 2" "" ""
wrong "the sampler has another core: 6, and the measured one is 2,6" "2 6" "" ""
wrong "the sampler has another core: 3, and the measured one is 2-3" "2 3" sys/devices/system/cpu/cpu2/topology/thread_siblings_list 2-3
wrong "one core for each: 02 and 1" "02 1" "" ""
wrong "one core for each: 2 and 1,2" "2 1,2" "" ""
wrong "automatic updates, snapd.service: active" "2 1" units/snapd.service active
wrong "automatic updates, apt-daily.timer: not reported" "2 1" units/apt-daily.timer ""
later $T/fits 21
if got=$(machine $T/fits "2 1"); then fail "machine.sh takes a load"; fi
case $got in *"BAD  no other load: "*) ;; *) fail "machine.sh: another reason: $got" ;; esac

[ "$(uname -s)" = Linux ] || { echo "the scripts of the measurement as expected, without the runs"; exit; }
echo 4000000 >$T/clock && echo 50000 >$T/temperature
# Two of the processors that this shell may use.
allowed=$(taskset -cp $$ | sed 's/.*: //' | tr , '\n' | awk -F - '{ for (i = $1; i <= $NF; i++) print i }')
CORE=$(echo "$allowed" | head -1) SAMPLER_CORE=$(echo "$allowed" | tail -1)
export CORE SAMPLER_CORE TOOLS=out/measure CLOCK=$T/clock TEMPERATURE=$T/temperature MACHINE=true ROUNDS=2
C=out/measure/control
printf '#!/bin/sh\n{ taskset -cp $$; env | grep -v "^PWD=\\|^_=\\|^SHLVL=\\|^OLDPWD="; } >%s; exec %s\n' "$PWD/$T/told.txt" "$PWD/$C" >$T/told && printf '#!/bin/sh\nexit 3\n' >$T/three && printf '#!/bin/sh\nkill -9 $$\n' >$T/killed &&
    printf '#!/bin/sh\n%s | head -900\n' "$PWD/$C" >$T/short && chmod +x $T/told $T/three $T/killed $T/short || exit 1
{ echo "w a-checked $C $CONTROL"; echo "w told-both $T/told $CONTROL"; } >$T/programs
measure/attempt.sh $T/attempt $T/programs 3 10 2>$T/log || fail "attempt.sh: $(cat $T/log)"
[ ! -e $T/attempt/broken_off.txt ] && [ "$(find $T/attempt -name '*.frames' -size +0 | wc -l)" = 6 ] || fail "attempt.sh: not six runs"
# The program has the measured core only, and an empty environment.
[ "$(sed 's/.*: //' $T/told.txt)" = "$CORE" ] || fail "start: $(cat $T/told.txt)"
for f in $T/attempt/r1/w.a-checked $T/attempt/r2/control; do
    line=$(measure/figures.sh "${f%/*}" "${f##*/}" "$CONTROL") || fail "figures.sh: $f"
    # shellcheck disable=SC2086 # thirteen words
    set -- $line
    [ $# = 10 ] && [ "$3" -gt 100000 ] && [ "$4" -ge 5 ] && [ "$5 $6 $7 $8 $9" = "4000000 4000000 4000000 50000 50000" ] || fail "figures.sh: other values of the sensors: $f"
done
off() { # what broken_off.txt must say, program, checksum
    n=$((n + 1))
    echo "w x-checked $2 $3" >$T/programs$n
    if measure/attempt.sh "$T/off$n" $T/programs$n 3 10 2>/dev/null; then fail "attempt.sh takes: $1"; fi
    [ "$(tail -1 "$T/off$n/broken_off.txt")" = "w.x-checked: $1" ] || fail "another reason: $(cat "$T/off$n/broken_off.txt")"
}
off "status 3" $T/three "$CONTROL"
off "status 137" $T/killed "$CONTROL"
off "status 127" $T/not_there "$CONTROL"
off "the output is not 1,050 frames and the checksum 8" $C 8
off "the output is not 1,050 frames and the checksum $CONTROL" $T/short "$CONTROL"
if MACHINE=false measure/attempt.sh $T/changed $T/programs 3 10 2>/dev/null || [ ! -s $T/changed/broken_off.txt ]; then fail "a change of the machine is not found"; fi
measure/attempt.sh $T/outside $T/programs 3 10 2>/dev/null & p=$!
i=0
until [ -s $T/outside/order.txt ] || [ $((i += 1)) -gt 200 ]; do sleep 0.05; done
kill $p; wait $p
grep -q "stopped from outside" $T/outside/broken_off.txt || fail "an attempt that was stopped does not say so"
# start kills what a program leaves behind, a program that takes too long, and all when it is asked to end.
printf '#!/bin/sh\nsleep 300 & echo $! >%s\n[ "$1" ] || exit 0\n' "$PWD/$T/left.txt" >$T/leaves && printf '#!/bin/sh\nsleep 300 & echo $! >%s\nwait\n' "$PWD/$T/left.txt" >$T/stays && chmod +x $T/leaves $T/stays || exit 1
left() { # what was done
    read -r p <$T/left.txt || fail "no process: $1"
    i=0
    while kill -0 "$p" 2>/dev/null; do
        [ $((i += 1)) -lt 200 ] || { kill -9 "$p"; fail "a process stays behind: $1"; }
        sleep 0.05
    done
}
out/measure/start "$CORE" 60 $T/leaves.out $T/leaves.end $T/leaves && grep -q '^0 [1-9]' $T/leaves.end || fail "start: a program that leaves a process"
left "after the end"
out/measure/start "$CORE" 1 $T/stays.out $T/stays.end $T/stays && grep -q '^137 [1-9]' $T/stays.end || fail "start: a program that takes too long"
left "after the time"
: >$T/left.txt
out/measure/start "$CORE" 60 $T/asked.out $T/asked.end $T/stays & p=$!
i=0
until [ -s $T/left.txt ] || [ $((i += 1)) -gt 200 ]; do sleep 0.05; done
kill $p && wait $p
left "after a signal"
: >$T/left.txt
# shellcheck disable=SC2016
sh -c '"$1" "$2" 60 "$3.out" "$3.end" "$4" & i=0; until [ -s "$5" ] || [ $((i += 1)) -gt 200 ]; do sleep 0.05; done' - out/measure/start "$CORE" $T/alone $T/stays $T/left.txt
left "after the end of the script"

REHEARSAL=1 measure/attempt.sh $T/rehearsal $T/programs 3 10 || fail "the rehearsal fails"
if REHEARSAL=1 measure/attempt.sh $T/rehearsal_wrong $T/programs$n 3 10 2>/dev/null; then fail "a rehearsal takes a wrong program"; fi
[ "$(tail -1 $T/rehearsal_wrong/broken_off.txt)" = "w.x-checked: the output is not 1,050 frames and the checksum $CONTROL" ] || fail "rehearsal: another reason"
[ -z "$(find $T/rehearsal $T/rehearsal_wrong -name 'w.*.frames' -o -name 'w.*.samples')" ] || fail "the rehearsal keeps times"
[ "$(cat $T/rehearsal/r*/w.*.end | sort -u)" = 0 ] || fail "the rehearsal keeps the memory"
measure/interference.sh $T/interference 3 10 || fail "interference.sh fails"
grep -Eq '^(accepted|refused) [0-9.]+ [0-9.]+$' $T/interference/result.txt || fail "interference.sh: no result"
echo "the scripts of the measurement as expected"
