#!/bin/sh
# Tests the scripts of the measurement without measuring a program: with data made here, whose
# figures are known, and with the control in place of the programs.
#   1. order.awk: every program once in each round, the same order for the same seed with every awk.
#   2. figures.sh and evaluate.sh: known figures, and each limit just kept and just broken.
#      An attempt with damaged data has no verdict.
#   3. interference.awk: a difference of just 1% and a little more. machine.sh: a system made here that
#      fits, and the same with one thing wrong at a time.
#   4. drawing.awk and clock.awk: known figures, and data that cannot be right.
#   5. run.sh, clock.sh, drawing.sh, attempt.sh and interference.sh, also with programs that are wrong.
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

# Runs a test beside the others, at most four at a time; all waits for them.
running=""
beside() {
    "$@" &
    running="$running $!"
    [ "$(echo "$running" | wc -w)" -lt 4 ] || all
}
all() {
    for p in $running; do wait "$p" || exit 1; done
    running=""
}

# An attempt with ten rounds. In round r the measured frames of a program take its base + 100 * r +
# each of 0 to 999 once, so the median is base + 100 * r + 499.5 and the 99th percentile base +
# 100 * r + 989. The frames before take much longer.
export MADE=1
n_wrong=0
system=Linux
made() { # directory, awk code that changes base, rate, memory, samples, warning or pressure for a program p in round r
    mkdir "$1" && echo $system >"$1/system.txt" || return 1
    for p in w.a-checked w.b-checked w.c-checked w.d-both w.e-practical; do echo "w ${p#w.} none 7"; done >"$1.list"
    awk -v seed=9 -v rounds=10 -f measure/order.awk "$1.list" >"$1/order.txt" || return 1
    for r in 1 2 3 4 5 6 7 8 9 10; do
        mkdir "$1/r$r" || return 1
        for p in control w.a-checked w.b-checked w.c-checked w.d-both w.e-practical; do
            [ $p = control ] && checksum=$CONTROL || checksum=7
            awk -v p="$p" -v checksum="$checksum" -v r=$r -v f="$1/r$r/$p" "BEGIN {
                base = p ~ /control/ ? 800000 : p ~ /b-/ ? 1060000 : p ~ /c-/ ? 1049000 : p ~ /d-/ ? 1200000 : 1000000
                rate = 5000000; memory = 4096; samples = 50; warning = pressure = calm = moment = behind = \"-\"; fast = 990
                $2
                at = 9007200000000000
                printf \"%.0f %.0f - - - -\\n\", at - 9, at - 5 >(f \".samples\")
                for (i = 1; i <= 1050; i++) {
                    time = i <= 50 ? 9000000 : base + 100 * r + (i * 387) % 1000
                    printf \"%.0f %d\\n\", at, time >(f \".frames\")
                    if (i > 50 && i % 20 == 0 && samples-- > 0) printf \"%.0f %.0f %s %d %s %s\\n\", at + 5, at + 9, (rate == \"-\" ? rate : rate + i), 60000 + r, (i == 700 && moment != \"-\" ? moment : warning), (i == 500 ? pressure : calm) >(f \".samples\")
                    else if (i <= 50) printf \"%.0f %.0f 1 1 9 9\\n\", at + 5, at + 9 >(f \".samples\")
                    at += time + 10
                }
                printf \"%.0f %.0f - - %s %s\\n%.0f %.0f - - 9 9\\n\", at + 5, at + 9, behind, (behind == \"-\" ? calm : behind), at + 15, at + 19 >(f \".samples\")
                print checksum \"\" >(f \".frames\")
                print 0, memory * r >(f \".end\")
                if (fast == \"-\") print \"- - - -\" >(f \".end.cores\")
                else printf \"10000000 %.0f 41000000 %.0f\\n\", fast * 10000, fast * 10 * (4000 + r) >(f \".end.cores\")
            }" || return 1
        done
    done
}
evaluated() { # name, awk code, what verdict.txt must be
    made "$T/$1" "$2" || fail "$1: not made"
    got=$(measure/evaluate.sh "$T/$1" "$T/$1.list" 9 801049.5 2>&1) || fail "$1: $got"
    [ "$(echo "$got" | LC_ALL=C sort)" = "$(echo "$3" | LC_ALL=C sort)" ] || fail "$1: the verdict is $got"
}
line() { grep -Fqx -- "$3" "$T/$1/$2" || fail "$1: $2 has no line '$3': $(cat "$T/$1/$2")"; }
evaluated right "" steady
line right programs.txt "w a-checked | 1001049.5 1000599.5 1001499.5 | 1001539 1001089 1001989 | 22528 4096 40960 | 5000550 5000060 5001040 | 60005.5 60001 60010 | -"
line right pairs.txt "checked w told apart: a-checked b-checked"
line right pairs.txt "checked w not told apart: a-checked c-checked"
line right pairs.txt "checked w told apart: a-checked d-both"
line right pairs.txt "practical w told apart: e-practical d-both"
[ "$(grep -vc '^#' "$T/right/pairs.txt")" = 7 ] || fail "right: other pairs: $(cat "$T/right/pairs.txt")"
beside evaluated one_round 'if (p ~ /d-/ && r == 3) base = 900000' steady
beside evaluated control_kept 'if (p == "control" && r == 4) base = 800000 * 1.0295' steady
beside evaluated control_slow 'if (p == "control" && r == 4) base = 800000 * 1.0305' "unsteady
  control: the median of round 4 is too far from the reference"
beside evaluated control_fast 'if (p == "control" && r == 9) base = 800000 * 0.9695' "unsteady
  control: the median of round 9 is too far from the reference"
beside evaluated clock_kept 'if (p ~ /a-/ && r == 2) rate = 4755000' steady
beside evaluated clock_low 'if (p ~ /a-/ && r == 2) rate = 4745000; if (p ~ /control/ && r == 1) rate = 4000000' "unsteady
  control control: the clock rate of round 1 is too low
  w a-checked: the clock rate of round 2 is too low"
beside evaluated samples_kept 'if (p ~ /b-/) samples = r == 5 ? 4 : 5' steady
beside evaluated samples_few 'if (p ~ /b-/) samples = r > 8 ? 4 : 5' "unsteady
  w b-checked: the clock rate of only 8 runs was recorded"
none="unsteady"
for p in "control control" "w a-checked" "w b-checked" "w c-checked" "w d-both" "w e-practical"; do
    none="$none
  $p: the clock rate of only 0 runs was recorded"
done
beside evaluated no_clock 'rate = "-"' "$none"
all
# The same on the Mac, which has no clock rate but may warn of heat.
system=Darwin
quiet='rate = "-"; warning = 0; pressure = calm = 0'
beside evaluated mac "$quiet; if (p ~ /a-/ && r == 3) fast = 800" steady
beside evaluated mac_slow_cores "$quiet; if (p ~ /a-/ && r == 3 || p ~ /control/ && r == 7) fast = 799" "unsteady
  control control: round 7 was on the fast cores for only 79.9%
  w a-checked: round 3 was on the fast cores for only 79.9%"
# 79.99% is not enough either.
beside evaluated mac_almost "$quiet; if (p ~ /b-/ && r == 5) fast = 799.9" "unsteady
  w b-checked: round 5 was on the fast cores for only 79.9%"
beside evaluated mac_no_cores "$quiet; if (p ~ /e-/ && r == 10) fast = \"-\"" "unsteady
  w e-practical: not known on which cores round 10 was"
beside evaluated mac_pressure "$quiet; if (p ~ /c-/ && r == 4) pressure = 3" "unsteady
  w c-checked: the thermal pressure was above nominal in round 4"
beside evaluated mac_short_pressure "$quiet; if (p ~ /c-/ && r == 4) pressure = 255" "unsteady
  w c-checked: the thermal pressure changed for a moment in round 4, to a level that is not known"
beside evaluated mac_gap_pressure "$quiet; if (p ~ /b-/ && r == 2) pressure = \"-\"" "unsteady
  w b-checked: the thermal pressure of round 2 was not recorded"
beside evaluated mac_no_pressure "$quiet; if (p ~ /b-/ && r == 1) warning = pressure = calm = \"-\"" "unsteady
  w b-checked: the thermal pressure of round 1 was not recorded"
beside evaluated mac_warned "$quiet; if (p ~ /b-/ && r == 6) warning = 5" "unsteady
  w b-checked: the system warned of heat in round 6"
# One sample is enough, and so is the first one after the frames if there was none in them.
beside evaluated mac_moment "$quiet; if (p ~ /control/ && r == 2) moment = 255" "unsteady
  control control: the system warned of heat in round 2"
beside evaluated mac_gap "$quiet; if (p ~ /d-/ && r == 8) { samples = 0; behind = 5 }" "unsteady
  w d-both: the system warned of heat in round 8
  w d-both: the thermal pressure was above nominal in round 8"
beside evaluated mac_no_gap "$quiet; if (p ~ /d-/ && r == 8) { samples = 0; behind = 0 }" steady
all
system=Linux
[ "$(sed -n 's/^w c-checked .*| //p' $T/mac_pressure/programs.txt) $(sed -n 's/^w a-checked .*| //p' $T/mac/programs.txt)" = "3 0" ] || fail "mac: another pressure: $(cat $T/mac/programs.txt)"
[ "$(sed -n 's/^w c-checked .*| //p' $T/mac_short_pressure/programs.txt)" = unknown ] || fail "mac: a pressure that nobody knows: $(cat $T/mac_short_pressure/programs.txt)"
line mac programs.txt "w a-checked | 1001049.5 1000599.5 1001499.5 | 1001539 1001089 1001989 | 22528 4096 40960 | 4005500 4001000 4010000 | 60005.5 60001 60010 | 0"
grep "^w e-practical | " $T/mac_no_cores/programs.txt | grep -Fq " | 4005000 4001000 4009000 | " || fail "mac: the clock rate with one missing: $(cat $T/mac_no_cores/programs.txt)"
line mac cores.txt "3 w a-checked 80.0 4003000"
line mac cores.txt "10 control control 99.0 4010000"
[ "$(wc -l <$T/mac/cores.txt)" -eq 60 ] || fail "mac: not the cores of every run"
[ ! -e $T/right/cores.txt ] || fail "cores of Linux"
for wrong in 's/ .*//' 's/^10000000/9000000/' 's/^/x/' d 's/ 9900000 / x /' 's/ 9900000 / 0 /' 's/ 41000000 / x /' 's/ 41000000 / 30000000 /' 's/39619800/x/' 's/39619800/0/' 's/^10000000/-/' 's/$/ 1/'; do
    sed "$wrong" $T/mac/r2/w.d-both.end.cores >$T/cores && cp -R $T/mac "$T/mac_wrong$((n_wrong += 1))" && cp $T/cores "$T/mac_wrong$n_wrong/r2/w.d-both.end.cores" || exit 1
    if got=$(measure/evaluate.sh "$T/mac_wrong$n_wrong" $T/mac.list 9 801049.5 2>&1); then fail "taken: $wrong in the cores"; fi
    case $got in *"not known on which cores: round 2, w.d-both") ;; *) fail "another reason: $got" ;; esac
done
line one_round pairs.txt "checked w not told apart: a-checked d-both"
# One thing wrong in the data of an attempt that was right.
damage() { # directory, what must be said, file, sed script for it
    d=$1
    shift
    cp -R $T/right "$d" && sed "$3" "$T/right/$2" >"$d/$2" || fail "not damaged: $2"
    if cmp -s "$T/right/$2" "$d/$2"; then fail "nothing changed in $2"; fi
    if got=$(measure/evaluate.sh "$d" $T/right.list 9 801049.5 2>&1); then fail "taken: $3 in $2"; fi
    case $got in *"$1"*) ;; *) fail "another reason: $got" ;; esac
}
damages=0
damaged() { beside damage "$T/damaged_$((damages += 1))" "$@"; }
damaged "another order than that of the seed" order.txt 5d
damaged "another order than that of the seed" order.txt 's/^7 w a-checked/7 w b-checked/'
damaged "w.a-checked: status 137" r3/w.a-checked.end 's/^0/137/'
damaged "w.a-checked: no memory" r3/w.a-checked.end 's/ .*//'
damaged "w.d-both: the output is not" r10/w.d-both.frames 700d
damaged "control: the output is not" r2/control.frames '$s/.$/0/'
damaged "w.d-both: samples of another form" r10/w.d-both.samples '60s/ .*//'
damaged "w.d-both: samples of another form" r10/w.d-both.samples '60s/ [0-9]* \([0-9]* - -\)$/ 0 \1/'
damaged "w.d-both: samples of another form" r10/w.d-both.samples '60s/ [0-9]* \([0-9]* - -\)$/ x \1/'
damaged "w.d-both: samples of another form" r10/w.d-both.samples '60s/ - -$//'
damaged "w.d-both: no sample before" r10/w.d-both.samples 1d
damaged "w.d-both: no sample before" r10/w.d-both.samples '$!N;$!P;$!D;$d'
all
if got=$(MADE="" measure/evaluate.sh $T/right $T/right.list 9 801049.5 2>&1); then fail "another list is taken"; fi
case $got in "the list is not that of measure/programs.sh") ;; *) fail "another reason: $got" ;; esac
if got=$(measure/evaluate.sh $T/right $T/right.list 8 801049.5 2>&1); then fail "another seed is taken"; fi
if measure/evaluate.sh $T/right $T/right.list 9 0 >/dev/null 2>&1; then fail "a reference of 0 is taken"; fi

# The report for the limits, from three programs in ten rounds: the reference is 1000, the control is 3% above it in
# round 4 and one copy 5% below in round 9; the clock rate of the other is 4% low once and missing twice.
awk 'BEGIN {
    for (r = 1; r <= 10; r++) {
        print r, "control control", (r == 4 ? 1030 : 1000), "9 9", 50, "9", 100, "9 9 9", 60000 + r, "- -"
        print r, "copies a-both", (r == 9 ? 950 : 1010), "9 9", 40 + r, "9", 100, "9 9 9 9 0", (r == 5 ? 255 : 1)
        print r, "copies b-both", 1020, "9 9", (r == 2 || r == 7 ? r " - - -" : "60 9 " (r == 3 ? 96 : 100) " 9"), "9 9 9 0 0"
    } }' >$T/copies.txt
for r in 1 2 3 4 5 6 7 8 9 10; do echo "$r control control $((r == 6 ? 74 : 90)).5 $((4000 + r))"; echo "$r copies a-both $([ $r = 1 ] && echo '- -' || echo '96.0 4100')"; echo "$r copies b-both 97.0 -"; done >$T/copies.cores
report() { # what comes out, system, files
    want=$1 system_of=$2
    shift 2
    got=$(awk -v on="$system_of" -v reference=1000 -v copies=2 -v times=10 -f measure/control_runs.awk "$@") && [ "$got" = "$want" ] || fail "another report: $got"
}
report "control_percent: the control of a round is at most 3.00% from the reference, any run -5.00%
clock_percent: a run is at most 4.00% below the others of its program
clock_samples: at least 2 in a run
clock_runs: at least 8 of 10 runs of a program have a clock rate
apart_percent: 1 pairs, at most 1.00% apart; 1 of them have the same order in every round, at most 1.00% apart
temperature: at most 60.0 degrees" Linux $T/copies.txt
report "control_percent: the control of a round is at most 3.00% from the reference, any run -5.00%
apart_percent: 1 pairs, at most 1.00% apart; 1 of them have the same order in every round, at most 1.00% apart
fast_percent: a run is at least 74.5% of its time on the fast cores, 1 of 30 runs not known
fast_percent: runs under 50%: 0, 55%: 0, 60%: 0, 65%: 0, 70%: 0, 75%: 1, 80%: 1, 85%: 1, 90%: 1, 95%: 10
mean clock rate of a run on the fast cores: 4001 to 4100 kHz
heat: highest warning 0, highest pressure 1; the pressure of 10 runs is not known, and in 1 it changed for a moment
temperature: at most 60.0 degrees" Darwin $T/copies.txt $T/copies.cores
sed 's/ [^ ]* [^ ]*$/ - -/' $T/copies.cores >$T/copies.none
sed 's/ [^ ]* [^ ]*$/ - -/' $T/copies.txt >$T/copies.cold
awk -v on=Darwin -v reference=1000 -v copies=2 -v times=10 -f measure/control_runs.awk $T/copies.cold $T/copies.none >$T/copies.report && grep -Fqx "mean clock rate of a run on the fast cores: - to - kHz" $T/copies.report &&
    grep -Fqx "fast_percent: a run is at least - of its time on the fast cores, 30 of 30 runs not known" $T/copies.report && grep -Fq "heat: highest warning -, highest pressure -; the pressure of 30 runs" $T/copies.report || fail "another report: $(cat $T/copies.report)"
if awk -v on=Linux -v reference=0 -v copies=2 -v times=10 -f measure/control_runs.awk $T/copies.txt >/dev/null; then fail "control_runs.awk takes a reference of 0"; fi
if sed 1d $T/copies.cores | awk -v on=Darwin -v reference=1000 -v copies=2 -v times=10 -f measure/control_runs.awk $T/copies.txt - >/dev/null; then fail "control_runs.awk takes a run without its cores"; fi
for change in '/copies b-both/d' '$d'; do
    if sed "$change" $T/copies.txt | awk -v on=Linux -v reference=1000 -v copies=2 -v times=10 -f measure/control_runs.awk - >/dev/null; then fail "control_runs.awk takes $change"; fi
done
# A program without any clock rate does not hide that of another one, and 3.001% is more than 3%.
awk '$3 == "b-both" { $8 = $9 = $10 = "-" } $1 == 4 && $3 == "control" { $4 = 1030.01 } { print }' $T/copies.txt >$T/copies.hidden
sed 's/ 100 9 9 9 60003 / 90 9 9 9 60003 /' $T/copies.hidden | awk -v on=Linux -v reference=1000 -v copies=2 -v times=10 -f measure/control_runs.awk - >$T/copies.report && grep -Fqx "clock_percent: a run is at most 10.00% below the others of its program" $T/copies.report &&
    grep -Fqx "clock_runs: at least 0 of 10 runs of a program have a clock rate" $T/copies.report && grep -Fq "at most 3.01% from the reference" $T/copies.report || fail "another report: $(cat $T/copies.report)"
# The first of each eleven builds does not count.
awk 'BEGIN { for (i = 1; i <= 22; i++) print (i % 11 == 1 ? 900 : i == 5 ? 110 : i == 20 ? 125 : 100) }' >$T/control_builds
[ "$(awk -v part=2 -v builds=22 -f measure/control_runs.awk $T/control_builds)" = "control_build_percent: attempt 1, the slowest of ten builds 10.00% more than the fastest
control_build_percent: attempt 2, the slowest of ten builds 25.00% more than the fastest" ] || fail "another report of the builds"
for change in 3d 's/^110$/0/' 's/^110$/x/'; do
    if sed "$change" $T/control_builds | awk -v part=2 -v builds=22 -f measure/control_runs.awk >/dev/null; then fail "control_runs.awk takes $change"; fi
done

# The map of Chidoli is in both tables of maps.
awk '$2 == "w" { next } { print }' $T/right/runs.txt >$T/maps.txt
for r in 1 2 3 4 5 6 7 8 9 10; do
    echo "$r maps chidoli_clang-both 200 300 4096 9 5 5 5 6 6 6 - -"
    echo "$r maps rust-checked 100 300 4096 9 5 5 5 6 6 6 - -"
    echo "$r maps_same_hash c_clang-checked 150 300 4096 9 5 5 5 6 6 6 - -"
    echo "$r maps_same_hash c_gcc-practical 300 300 4096 9 5 5 5 6 6 6 - -"
done >>$T/maps.txt
mkdir $T/maps && awk -v on=Linux -v reference=801049.5 -v D=$T/maps -f measure/evaluate.awk measure/limits.txt $T/maps.txt || fail "the maps have no figures"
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
mkdir -p $T/bin && printf '#!/bin/sh\ncat "$FAKE/units/$2"\n' >$T/bin/systemctl && printf '#!/bin/sh\necho "$SYSTEM"\n' >$T/bin/uname && chmod +x $T/bin/systemctl $T/bin/uname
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
    SYSTEM=Linux FAKE=$1 SYS=$1/sys PROC=$1/proc CORE=${2% *} SAMPLER_CORE=${2#* } PATH=$PWD/$T/bin:$PATH measure/machine.sh "$3"
}
# While machine.sh waits, its processors do as much as is said here, of 1,000.
# shellcheck disable=SC2016
printf '#!/bin/sh\n[ ! -e "$FAKE/no_sleep" ] && cp "$FAKE/proc/later" "$FAKE/proc/stat"\n' >$T/bin/sleep && chmod +x $T/bin/sleep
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
# A reading of the load that is missing or wrong, before or after.
for load in "" "cpu 10 20 30" "cpu 10 20 x 1000 5 6 7 0" "cpu0 10 20 30 1000 5 6 7 0"; do
    for when in stat later; do
        later $T/fits 20 && echo "$load" >$T/fits/proc/$when
        if got=$(machine $T/fits "2 1"); then fail "machine.sh takes the load '$load'"; fi
        [ "$(echo "$got" | grep -v '^ok ')" = "BAD  no other load: not known" ] || fail "machine.sh: $got"
    done
done
cp -R $T/fits $T/no_sleep && later $T/no_sleep 20 && : >$T/no_sleep/no_sleep
if machine $T/no_sleep "2 1" >/dev/null; then fail "machine.sh does not wait"; fi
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

# The same for the Mac, with programs made here in place of its own. Each prints a file with its name and arguments.
for c in pmset tmutil notifyutil; do
    printf '#!/bin/sh\ncat "$FAKE/%s$(echo " $*" | tr -d " ./")"\n' $c >$T/bin/$c && chmod +x $T/bin/$c || exit 1
done
mac() { # directory
    mkdir -p "$1/proc" "$1/tools" && printf '#!/bin/sh\ncat "$FAKE/proc/stat"\n' >"$1/tools/counts" && chmod +x "$1/tools/counts" || exit 1
    printf "Now drawing from 'AC Power'\n -InternalBattery-0 (id=1)\t100%%; charged\n" >"$1/pmset-gbatt"
    printf 'System-wide power settings:\nCurrently in use:\n sleep                0\n lowpowermode         0\n' >"$1/pmset-g"
    printf 'Note: No thermal warning level has been recorded\nNote: No performance warning level has been recorded\n' >"$1/pmset-gtherm"
    echo "com.apple.system.thermalpressurelevel 0" >"$1/notifyutil-gcomapplesystemthermalpressurelevel"
    printf 'Backup session status:\n{\n    ClientID = "com.apple.backupd";\n    Percent = "-1";\n    Running = 0;\n}\n' >"$1/tmutilstatus"
}
on_mac() { SYSTEM=Darwin FAKE=$1 TOOLS=$1/tools PATH=$PWD/$T/bin:$PATH measure/machine.sh "$2"; }
mac $T/mac_fits
later $T/mac_fits 20
got=$(on_mac $T/mac_fits) || fail "machine.sh refuses a Mac that fits: $got"
[ "$(echo "$got" | grep -c '^ok ')" = 6 ] || fail "machine.sh: not six conditions of the Mac: $got"
[ "$(on_mac $T/mac_fits still | grep -c '^ok ')" = 3 ] || fail "machine.sh: not three conditions of the Mac during an attempt"
later $T/mac_fits 21
if got=$(on_mac $T/mac_fits); then fail "machine.sh takes a load of the Mac"; fi
case $got in *"BAD  no other load: "*) ;; *) fail "machine.sh: another reason: $got" ;; esac
wrong_mac() { # what must be the only bad line, "still" if it is asked then too, file, sed script
    n=$((n + 1))
    mac "$T/wrong$n" && later "$T/wrong$n" 20
    sed "$4" "$T/mac_fits/$3" >"$T/wrong$n/$3"
    if cmp -s "$T/mac_fits/$3" "$T/wrong$n/$3"; then fail "nothing changed: $4"; fi
    for when in "" ${2:+"$2"}; do
        if got=$(on_mac "$T/wrong$n" "$when"); then fail "machine.sh takes: $1"; fi
        [ "$(echo "$got" | grep -v '^ok ')" = "BAD  $1" ] || fail "machine.sh: $got"
    done
}
wrong_mac "mains power: Now drawing from 'Battery Power'" still pmset-gbatt 's/AC Power/Battery Power/'
wrong_mac "no mode that saves power: 1" still pmset-g '/lowpower/s/0/1/'
wrong_mac "no mode that saves power: not reported" still pmset-g '/lowpower/d'
wrong_mac "no backup runs: 1" still tmutilstatus '/Running/s/0/1/'
wrong_mac "no warning of heat: Thermal Warning Level = 5" "" pmset-gtherm '1s/.*/Thermal Warning Level = 5/'
wrong_mac "no warning of heat: " "" pmset-gtherm 1d
wrong_mac "no thermal pressure: 2" "" notifyutil-gcomapplesystemthermalpressurelevel 's/0$/2/'

# The measured frames in a mixed order: half of them have shares from 10% to 34.9%, the others from 65% to
# 89.9%, and they take from 1,000 to 7,000. The warm-up has 90%.
awk -v frames=$T/drawn.frames -v calls=$T/drawn 'BEGIN {
    for (i = 1; i <= 1050; i++) {
        p = i * 7 % 1000
        time = i <= 50 ? 1 : 1 + p % 7
        print 10000 * i, 1000 * time >frames
        print time * (i <= 50 ? 900 : p < 500 ? 100 + int(p / 2) : 400 + int(p / 2)) >calls
    }
    print 7 >frames
}'
gives() { # what must be printed, status, command
    want=$1 status=$2
    shift 2
    got=$("$@")
    set -- "$?" "$@"
    [ "$got" = "$want" ] && [ "$1" = "$status" ] || fail "$4: status $1, $got and must be $want"
}
drawing() { # what must be printed, status, sed script for the calls
    sed "$3" $T/drawn >$T/drawn.other
    gives "$1" "$2" awk -f measure/drawing.awk $T/drawn.frames $T/drawn.other
}
frame=$(sed -n '950s/.* //p' $T/drawn.frames)
drawing "49.95 10.00 89.90" 0 ""
drawing "49.95 10.00 100.00" 0 "950s/.*/$frame/"
drawing "the call of frame 949 is longer than the frame" 1 "950s/.*/$((frame + 1))/"
drawing "the call of frame 949 takes no time" 1 "950s/.*/0/"
drawing "no time of a call in line 950" 1 "950s/.*/-5/"
drawing "not 1,050 calls" 1 900d
gives "" 0 awk -v quiet=1 -f measure/drawing.awk $T/drawn.frames $T/drawn
printf '%s\n' "20 31" "9 9.5" "100 1000" "21 30" "30 40" "22.5 28" "8 200" "101 101" "23 99" "19 29" >$T/runs
gives "21.75 8 101 35.5 9.5 1000" 0 awk -f measure/clock.awk $T/runs
for change in 5d "5s/ .*//" "5s/.*/30 x/" "5s/.*/30 29/"; do
    sed "$change" $T/runs >$T/runs.other
    if got=$(awk -f measure/clock.awk $T/runs.other); then fail "clock.awk takes $change: $got"; fi
done

echo 4000000 >$T/clock && echo 50000 >$T/temperature
if [ "$(uname -s)" = Darwin ]; then
    CORE=any SAMPLER_CORE=any own="echo : any" heat='[0-9-]* ([0-4]|255)'
else
    # Two of the processors that this shell may use.
    allowed=$(taskset -cp $$ | sed 's/.*: //' | tr , '\n' | awk -F - '{ for (i = $1; i <= $NF; i++) print i }')
    CORE=$(echo "$allowed" | head -1) SAMPLER_CORE=$(echo "$allowed" | tail -1) own='taskset -cp $$' heat='- -'
fi
export CORE SAMPLER_CORE TOOLS=out/measure CLOCK=$T/clock TEMPERATURE=$T/temperature MACHINE=true ROUNDS=2 WARM_UP=1
C=out/measure/control
printf '#!/bin/sh\n{ %s; env | grep -v "^PWD=\\|^_=\\|^SHLVL=\\|^OLDPWD="; } >%s; exec %s\n' "$own" "$PWD/$T/told.txt" "$PWD/$C" >$T/told && printf '#!/bin/sh\nexit 3\n' >$T/three && printf '#!/bin/sh\nkill -9 $$\n' >$T/killed &&
    printf '#!/bin/sh\n%s | head -900\n' "$PWD/$C" >$T/short && chmod +x $T/told $T/three $T/killed $T/short || exit 1
{ echo "w a-checked $C $CONTROL"; echo "w told-both $T/told $CONTROL"; } >$T/programs
measure/attempt.sh $T/attempt $T/programs 3 10 2>$T/log || fail "attempt.sh: $(cat $T/log)"
[ ! -e $T/attempt/broken_off.txt ] && [ "$(find $T/attempt/r? -name '*.frames' -size +0 | wc -l)" -eq 6 ] || fail "attempt.sh: not six runs"
# The warm-up: runs of the control, as valid as any, all before round 1, for at least the time asked for.
[ -s $T/attempt/warm_up/control_1.samples ] && measure/valid.sh $T/attempt/warm_up control_1 "$CONTROL" "" || fail "attempt.sh: no warm-up"
ROUNDS=1 WARM_UP=5 measure/attempt.sh $T/warm $T/programs 3 10 2>$T/log || fail "attempt.sh: $(cat $T/log)"
cat $T/warm/warm_up/*.samples | awk '{ if (NR == 1 || $1 + 0 < first) first = $1 + 0; if ($1 + 0 > last) last = $1 + 0 }
    END { printf "%.0f %.0f\n", (last - first) / 1000000, last / 1000000 }' >$T/warm.times && read -r lasted last <$T/warm.times
[ "$lasted" -ge 4000 ] || fail "attempt.sh: the warm-up is too short: $lasted ms"
awk -v last="$last" '{ if ($1 / 1000000 < last) early = 1 } END { exit early || !NR }' $T/warm/r1/control.samples || fail "attempt.sh: the warm-up is not before round 1"
# A warm-up with a clock that goes on by ten seconds in each run; so 120 seconds are over after 13 of them.
warm() { # how the clock is read
    (
        unset WARM_UP
        # shellcheck source=measure/warm_up.sh
        . measure/warm_up.sh
        clock=$1
        echo 1000 >"$T/warm.clock"
        # shellcheck disable=SC2329 # warm_up calls both
        date() { "$clock" "$T/warm.clock"; }
        # shellcheck disable=SC2329
        ten() { echo $(($(cat "$T/warm.clock") + 10)) >"$T/warm.clock"; }
        warm_up ten; echo "$? $warm_runs $warm_why"
    )
}
[ "$(sed -n 's/^warm_up_seconds \([0-9]*\) .*/\1/p' measure/limits.txt)" = 120 ] && [ "$(warm cat)" = "0 13 " ] && [ "$(warm false)" = "1 0 no clock for the warm-up" ] || fail "warm_up.sh: $(warm cat), $(warm false)"
if WARM_UP=x measure/attempt.sh $T/no_time $T/programs 3 10 2>/dev/null; then fail "attempt.sh takes a wrong time"; fi
[ "$(cat $T/no_time/broken_off.txt)" = "round 0, the warm-up:
no time for the warm-up" ] || fail "attempt.sh: another reason: $(cat $T/no_time/broken_off.txt)"
# The program has the measured core only, and an empty environment.
[ "$(sed 's/.*: //' $T/told.txt)" = "$CORE" ] || fail "start: $(cat $T/told.txt)"
# A Mac of CI is a virtual machine, which does not count where a program ran.
virtual=$(sysctl -n kern.hv_vmm_present 2>/dev/null)
for f in $T/attempt/r1/w.a-checked $T/attempt/r2/control; do
    line=$(measure/figures.sh "${f%/*}" "${f##*/}" "$CONTROL") || fail "figures.sh: $f"
    # shellcheck disable=SC2086 # twelve words
    set -- $line
    [ $# = 12 ] && [ "$3" -gt 100000 ] && [ "$4" -ge 5 ] && [ "$5 $6 $7 $8 $9 ${10}" = "4000000 4000000 4000000 50000 50000 50000" ] || fail "figures.sh: other values of the sensors: $f"
    echo "${11} ${12}" | grep -Eqx -- "$heat" || fail "figures.sh: other values of the heat: $f: ${11} ${12}"
    [ "$(grep -c "^cpu " "$f.stat")" = 2 ] || fail "run.sh: not two counts of the processors: $f"
    [ "$CORE" != any ] || { [ "$virtual" = 1 ] && [ "$(cat "$f.end.cores")" = "- - - -" ]; } || awk 'NF != 4 || $1 + 0 < $2 + 0 || $3 + 0 < $4 + 0 || $1 < 1000 || $3 < 1000 { bad = 1 } END { exit bad || NR != 1 }' "$f.end.cores" || fail "start: not on which cores: $(cat "$f.end.cores")"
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
out/measure/start $$ "$CORE" 60 $T/leaves.out $T/leaves.end $T/leaves && grep -q '^0 [1-9]' $T/leaves.end || fail "start: a program that leaves a process"
left "after the end"
: >$T/left.txt
out/measure/start $$ "$CORE" 1 $T/stays.out $T/stays.end $T/stays && grep -q '^137 [1-9]' $T/stays.end || fail "start: a program that takes too long"
left "after the time"
: >$T/left.txt
out/measure/start $$ "$CORE" 60 $T/asked.out $T/asked.end $T/stays & p=$!
i=0
until [ -s $T/left.txt ] || [ $((i += 1)) -gt 200 ]; do sleep 0.05; done
[ -s $T/left.txt ] || fail "start: the program did not begin"
kill $p && wait $p
left "after a signal"
: >$T/left.txt
# shellcheck disable=SC2016
sh -c '"$1" $$ "$2" 60 "$3.out" "$3.end" "$4" & i=0; until [ -s "$5" ] || [ $((i += 1)) -gt 200 ]; do sleep 0.05; done' - out/measure/start "$CORE" $T/alone $T/stays $T/left.txt
left "after the end of the script"

# start_mac.c with one thing changed, so that what is rare happens each time.
changed_start() { # name, sed script, seconds, program: gives the status and what is in the file of the end
    sed "$2" measure/start_mac.c >$T/start.c && ! cmp -s $T/start.c measure/start_mac.c && "${CC:-cc}" -std=c17 $T/start.c -o $T/start || fail "not changed: $2"
    $T/start $$ any "$3" "$T/$1.out" "$T/$1.end" "$4" 2>/dev/null
    echo "$? $(cut -d ' ' -f 1 "$T/$1.end" 2>/dev/null)"
}
if [ "$CORE" = any ]; then
    printf '#!/bin/sh\nsleep 2\n' >$T/two && chmod +x $T/two || exit 1
    # The time is over, but the program ends by itself before it is killed.
    [ "$(changed_start late 's/^    if (!ended) kill.*//' 1 $T/two)" = "0 137" ] || fail "start: one that took too long counts as ended"
    # When the program is waited for, nothing else is in its group.
    [ "$(changed_start group 's/^    while (wait4(/    if (!kill(-child, SIGKILL)) return 99;\n&/' 60 $T/leaves)" = "0 0" ] || fail "start: the program is waited for before its group ended"
    left "before the program is waited for"
fi

# A rehearsal has nothing of a program, also if it fails or is stopped: only the control and the order.
nothing() { # directory
    got=$(cd "$1" && find . -type f ! -name 'control.*' ! -path './warm_up/control_[0-9]*' ! -name rehearsal.sampler | LC_ALL=C sort | tr '\n' ' ')
    [ "$got" = "$2" ] || fail "the rehearsal keeps $got"
    [ "$(sort -u "$1"/r*/rehearsal.sampler)" = ready ] || fail "the rehearsal keeps something"
}
REHEARSAL=1 measure/attempt.sh $T/rehearsal $T/programs 3 10 || fail "the rehearsal fails"
nothing $T/rehearsal "./messages.txt ./order.txt ./system.txt "
[ ! -s $T/rehearsal/messages.txt ] || fail "the rehearsal keeps messages"
for wrong in "$n the output is not 1,050 frames and the checksum $CONTROL" "$((n - 4)) status 3"; do
    d=$T/rehearsal_${wrong%% *}
    if REHEARSAL=1 measure/attempt.sh "$d" "$T/programs${wrong%% *}" 3 10 2>/dev/null; then fail "a rehearsal takes a wrong program"; fi
    [ "$(tail -1 "$d/broken_off.txt")" = "w.x-checked: ${wrong#* }" ] || fail "rehearsal: another reason: $(cat "$d/broken_off.txt")"
    nothing "$d" "./broken_off.txt ./messages.txt ./order.txt ./system.txt "
done
REHEARSAL=1 measure/attempt.sh $T/rehearsal_stopped $T/programs 3 10 2>/dev/null & p=$!
i=0
until [ -s $T/rehearsal_stopped/r1/rehearsal.sampler ] || [ $((i += 1)) -gt 400 ]; do sleep 0.05; done
kill $p; wait $p
nothing $T/rehearsal_stopped "./broken_off.txt ./messages.txt ./order.txt ./system.txt "
# An attempt whose script is gone ends.
sh -c 'measure/attempt.sh "$1/left_alone" "$1/programs" 3 10 2>/dev/null & i=0; until [ -s "$1/left_alone/order.txt" ] || [ $((i += 1)) -gt 200 ]; do sleep 0.05; done' - $T
i=0
until [ -s $T/left_alone/broken_off.txt ] || [ $((i += 1)) -gt 600 ]; do sleep 0.05; done
grep -q "the script that began this is gone" $T/left_alone/broken_off.txt || fail "an attempt goes on without its script"
measure/interference.sh $T/interference 3 10 || fail "interference.sh fails"
[ -s $T/interference/warm_up/control_1.samples ] && [ "$(wc -l <$T/interference/medians.txt)" -eq 20 ] || fail "interference.sh: no warm-up, or it is counted"
grep -Eq '^(accepted|refused) [0-9.]+ [0-9.]+$' $T/interference/result.txt || fail "interference.sh: no result"
measure/clock.sh $T/clock_cost out/measure/clock 1 || fail "clock.sh fails"
grep -Eq '^([0-9.]+ ){5}[0-9.]+$' $T/clock_cost/result.txt && [ "$(wc -l <$T/clock_cost/runs.txt)" -eq 10 ] || fail "clock.sh: $(cat $T/clock_cost/result.txt)"
# Programs whose output is known.
made() { printf '#!/bin/sh\n/bin/cat %s\n/bin/cat %s >&2\n' "$PWD/$T/drawn.frames" "$PWD/$T/$1" >"$T/$1.sh" && chmod +x "$T/$1.sh"; }
sed 900d $T/drawn >$T/drawn_less
sed 950s/.*/0/ $T/drawn >$T/drawn_zero
{ cat $T/drawn && printf 987654321; } >$T/drawn_open
made drawn && made drawn_less && made drawn_zero && made drawn_open || exit 1
printf '%s\n' "sprites a-checked $PWD/$T/drawn.sh 7" "sprites b-checked $PWD/$T/drawn.sh 7" "sprites c-checked $PWD/$T/drawn.sh 7" >$T/draws.txt
measure/drawing.sh $T/drawing $T/draws.txt 7 0 || fail "drawing.sh fails"
[ "$(sort $T/drawing/result.txt)" = "sprites a-checked 49.95 10.00 89.90
sprites b-checked 49.95 10.00 89.90
sprites c-checked 49.95 10.00 89.90" ] || fail "drawing.sh: $(cat $T/drawing/result.txt)"
awk -v seed=7 -v rounds=1 -f measure/order.awk $T/draws.txt | cut -d ' ' -f 2,3 >$T/draws.order
cut -d ' ' -f 1,2 $T/drawing/result.txt | cmp - $T/draws.order || fail "drawing.sh: another order"
REHEARSAL=1 measure/drawing.sh $T/drawing_rehearsal $T/draws.txt 7 0 || fail "drawing.sh fails in a rehearsal"
cmp $T/drawing_rehearsal/result.txt $T/draws.order || fail "drawing.sh: another result of a rehearsal"
[ "$(cd $T/drawing_rehearsal && echo *)" = "machine.txt order.txt programs.txt rehearsal.sampler result.txt" ] || fail "the rehearsal of drawing.sh keeps something: $(ls $T/drawing_rehearsal)"
for bad in drawn_less drawn_zero drawn_open; do
    echo "sprites b-checked $PWD/$T/$bad.sh 7" >$T/draws_bad.txt
    for kept in "" 1; do
        if REHEARSAL=$kept measure/drawing.sh "$T/drawing_$bad$kept" $T/draws_bad.txt 7 0 2>$T/said; then fail "drawing.sh takes $bad"; fi
        [ -z "$kept" ] || ! grep -q 98765 $T/said || fail "drawing.sh tells a time in a rehearsal"
    done
done
if MADE="" measure/drawing.sh $T/drawing_short $T/draws.txt 7 0 2>/dev/null; then fail "drawing.sh takes a list without all programs"; fi
# All of them, and with the files of two exchanged. The first does not get beyond the first program.
sum=$(sed -n 's/^sprites //p' workloads/checksums.txt)
measure/programs.sh | sed -n "s|^sprites \\(.*\\)|sprites \\1 $PWD/$T/none/sprites.\\1 $sum|p" >$T/draws_all.txt
awk '{ line[NR] = $0; f[NR] = $3 } END { for (i = 1; i <= NR; i++) { $0 = line[i]; if (i < 3) $3 = f[3 - i]; print } }' $T/draws_all.txt >$T/draws_mixed.txt
if MADE="" measure/drawing.sh $T/drawing_all $T/draws_all.txt 7 0 2>$T/said; then fail "drawing.sh runs programs that are not there"; fi
! grep -q "the list" $T/said && [ -s $T/drawing_all/order.txt ] || fail "drawing.sh does not take the right list: $(cat $T/said)"
if MADE="" measure/drawing.sh $T/drawing_mixed $T/draws_mixed.txt 7 0 2>$T/said; then fail "drawing.sh takes exchanged files"; fi
grep -q "the list" $T/said || fail "drawing.sh: another reason than exchanged files: $(cat $T/said)"
if MACHINE=false measure/drawing.sh $T/drawing_changed $T/draws.txt 7 0 2>/dev/null; then fail "drawing.sh does not find a change of the machine"; fi
echo "the scripts of the measurement as expected"
