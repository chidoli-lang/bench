#!/bin/sh
# Tests the scripts of the measurement without measuring a program: with data made here, whose
# figures are known, and with the control in place of the programs.
#   1. order.awk: every program once in each round, the same order for the same seed with every awk.
#   2. figures.sh and evaluate.sh: known figures, and each limit just kept and just broken.
#   3. machine.sh: a system made here that fits, and the same with one thing wrong at a time.
#   4. On Linux run.sh, attempt.sh and interference.sh, also with programs that are wrong.
# The data of the last run stay in out/measure/scripts.
cd "$(dirname "$0")/.." || exit 1
measure/build.sh || exit 1
T=out/measure/scripts/$$
mkdir -p $T || exit 1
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
for seed in 0 "" x 2147483647; do ! order "$seed" >/dev/null || fail "order.awk takes the seed '$seed'"; done

# An attempt with ten rounds. In round r the measured frames of a program take its base + 100 * r +
# each of 0 to 999 once, so the median is base + 100 * r + 499.5 and the 99th percentile base +
# 100 * r + 989. The frames before take much longer.
made() { # directory, awk code that changes base, rate, memory or samples for a program p in round r
    mkdir "$1" && for r in 1 2 3 4 5 6 7 8 9 10; do
        mkdir "$1/r$r" || return 1
        for p in control w.a-checked w.b-checked w.c-checked w.d-both w.e-practical; do
            [ $p = control ] || echo "$r w ${p#w.} none 7" >>"$1/order.txt"
            awk -v p="$p" -v r=$r -v f="$1/r$r/$p" "BEGIN {
                base = p ~ /control/ ? 800000 : p ~ /b-/ ? 1060000 : p ~ /c-/ ? 1049000 : p ~ /d-/ ? 1200000 : 1000000
                rate = 5000000; memory = 4096; samples = 50
                $2
                at = 9007200000000000
                for (i = 1; i <= 1050; i++) {
                    time = i <= 50 ? 9000000 : base + 100 * r + (i * 387) % 1000
                    printf \"%.0f %d\\n\", at, time >(f \".frames\")
                    if (i > 50 && i % 20 == 0 && samples-- > 0) printf \"%.0f %.0f %d %d\\n\", at + 5, at + 9, rate + i, 60000 + r >(f \".samples\")
                    else if (i <= 50) printf \"%.0f %.0f 1 1\\n\", at + 5, at + 9 >(f \".samples\")
                    at += time + 10
                }
                print 7 >(f \".frames\")
                print 0, memory * r >(f \".end\")
            }" || return 1
        done
    done
}
evaluated() { # name, awk code, what verdict.txt must be
    made "$T/$1" "$2" || fail "$1: not made"
    got=$(measure/evaluate.sh "$T/$1" 801049.5) || fail "$1: $got"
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
evaluated no_clock 'samples = 0' steady
made $T/missing 'if (p ~ /c-/ && r == 6) f = "/dev/null"' 2>/dev/null
if measure/evaluate.sh $T/missing 801049.5 >/dev/null 2>&1; then fail "a missing run is not found"; fi
if measure/evaluate.sh $T/right 0 >/dev/null 2>&1; then fail "a reference of 0 is taken"; fi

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
    [ "$(echo "$got" | grep -v '^ok ')" = "BAD  $1" ] || fail "machine.sh: $got"
}
n=0
wrong "mains power: 0" "2 1" sys/class/power_supply/A/online 0
wrong "performance profile: balanced" "2 1" sys/firmware/acpi/platform_profile balanced
wrong "governor of the measured core: powersave" "2 1" sys/devices/system/cpu/cpu2/cpufreq/scaling_governor powersave
wrong "a fast core is measured: core 1, 3500000 of 5000000 kHz" "1 2" "" ""
wrong "the sampler has another core: 6, and the measured one is 2,6" "2 6" "" ""
wrong "the sampler has another core: 3, and the measured one is 2-3" "2 3" sys/devices/system/cpu/cpu2/topology/thread_siblings_list 2-3
wrong "automatic updates, snapd.service: active" "2 1" units/snapd.service active
wrong "automatic updates, apt-daily.timer: not reported" "2 1" units/apt-daily.timer ""
later $T/fits 21
if got=$(machine $T/fits "2 1"); then fail "machine.sh takes a load"; fi
case $got in *"BAD  no other load: "*) ;; *) fail "machine.sh: another reason: $got" ;; esac

[ "$(uname -s)" = Linux ] || { echo "the scripts of the measurement as expected, without the runs"; exit; }
echo 4000000 >$T/clock && echo 50000 >$T/temperature
export CORE=0 SAMPLER_CORE=1 CLOCK=$T/clock TEMPERATURE=$T/temperature MACHINE=true ROUNDS=2
C=out/measure/control
printf '#!/bin/sh\n{ taskset -cp $$; env | grep -v "^PWD=\\|^_=\\|^SHLVL=\\|^OLDPWD="; } >%s; exec %s\n' "$PWD/$T/told.txt" "$PWD/$C" >$T/told && printf '#!/bin/sh\nexit 3\n' >$T/three && printf '#!/bin/sh\nkill -9 $$\n' >$T/killed &&
    printf '#!/bin/sh\n%s | head -900\n' "$PWD/$C" >$T/short && chmod +x $T/told $T/three $T/killed $T/short || exit 1
{ echo "w a-checked $C $CONTROL"; echo "w told-both $T/told $CONTROL"; } >$T/programs
measure/attempt.sh $T/attempt $T/programs 3 10 2>$T/log || fail "attempt.sh: $(cat $T/log)"
[ ! -e $T/attempt/broken_off.txt ] && [ "$(find $T/attempt -name '*.frames' -size +0 | wc -l)" = 6 ] || fail "attempt.sh: not six runs"
# The program has the measured core only, and an empty environment.
[ "$(sed 's/.*: //' $T/told.txt)" = 0 ] || fail "start: $(cat $T/told.txt)"
for f in $T/attempt/r1/w.a-checked $T/attempt/r2/control; do
    line=$(measure/figures.sh "${f%/*}" "${f##*/}") || fail "figures.sh: $f"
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
until [ -s $T/outside/order.txt ]; do sleep 0.05; done
kill $p; wait $p
grep -q "stopped from outside" $T/outside/broken_off.txt || fail "an attempt that was stopped does not say so"
REHEARSAL=1 measure/attempt.sh $T/rehearsal $T/programs 3 10 || fail "the rehearsal fails"
[ -z "$(find $T/rehearsal -name 'w.*' ! -name '*.sampler' -size +0)" ] || fail "the rehearsal keeps times"
measure/interference.sh $T/interference 3 10 || fail "interference.sh fails"
grep -Eq '^(accepted|refused) [0-9.]+ [0-9.]+$' $T/interference/result.txt || fail "interference.sh: no result"
echo "the scripts of the measurement as expected"
