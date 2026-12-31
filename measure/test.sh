#!/bin/sh
# Tests the parts of the measurement that are no programs of a workload. It measures nothing, and
# no time is printed or kept.
#   1. The control does the same work with and without optimization: one fixed checksum.
#   2. samples.awk counts in lists made here exactly the samples that lie before, in and after the
#      frames, and none without a value.
#   3. The sampler writes down what is in the files at that moment, in the order of time; what is not
#      one whole number is "-"; it ends when it is asked to and when the script that uses it is gone,
#      and the pause is the one that was asked for.
#   4. Beside a run of the control there is a sample before the first frame, one after the last, and
#      at least five in the measured frames, so its clock is that of the frames.
#   5. With an error put into the sampler on purpose, step 3 or 4 fails.
# No step needs that something happens within a certain time, except that a process which does not
# end is given up after about ten seconds.
cd "$(dirname "$0")/.." || exit 1
T=out/measure
mkdir -p $T || exit 1
trap 'rm -f $T/times $T/samples $T/value.* $T/fault* $T/ready $T/pid $T/frames* $T/list*' EXIT
trap 'exit 1' HUP INT TERM
CC=${CC:-cc}
CONTROL=15394976705103029807
build() { "$CC" -std=c17 -Wall -Wextra -Werror "$@"; }
[ "$(uname -s)" = Darwin ] && heat="-framework IOKit" || heat=""
# shellcheck disable=SC2086 # several words
build -O2 measure/control.c programs/common/run_measure.c shared/bias.c -o $T/control &&
    build -O0 measure/control.c programs/common/run_measure.c shared/bias.c -o $T/control_0 &&
    build -O2 measure/sampler.c $heat -o $T/sampler || exit 1

LIMIT=120 programs/limited.sh $T/control_0 >$T/times && [ "$(tail -1 $T/times)" = $CONTROL ] || { echo "control: another checksum without optimization" >&2; exit 1; }

# Frame i of 1 to 1050 is from 100 * i to 100 * i + 50. The samples, with what each is:
awk 'BEGIN { for (i = 1; i <= 1050; i++) print 100 * i, 50; print 7 }' >$T/frames
# The same 9,007,200 seconds later, where nanoseconds are beyond 2^53.
later() { awk -v n="$1" '{ for (i = 1; i <= n && NF > 1; i++) $i = sprintf("9007200%09d", $i); print }'; }
later 1 <$T/frames >$T/frames_later
counted() { # what must be counted; the samples come from the input
    cat >$T/list
    later 2 <$T/list >$T/list_later
    for when in "" _later; do
        got=$(awk -v column=3 -f measure/samples.awk $T/frames$when $T/list$when)
        [ "$got" = "$1" ] || { echo "samples.awk: $got and must be $1 $when" >&2; exit 1; }
    done
}
counted "1 3 1" <<'L'
90 99 1
120 130 1
5060 5070 1
5110 5120 1
5160 5190 1
5195 5205 1
5210 5220 -
5240 5260 1
105060 105070 1
L
counted "0 0 0" <<'L'
5051 5099 1
5151 5199 1
L
counted "0 2 0" <<'L'
5150 5199 1
5199 5200 1
L
counted "0 0 0" <<'L'
90 99 -
5110 5120 -
105060 105070 -
L
counted "0 1 0" <<'L'
95 105060 1
L
counted "a sample of another form in line 2" <<'L'
90 99 1
98 120 1
L

begin() { # executable, pause, files
    : >$T/ready
    "$@" >$T/samples 2>$T/ready &
    pid=$!
    ready
}
ready() {
    i=0
    until grep -q ready $T/ready; do
        i=$((i + 1))
        [ $i -lt 200 ] || { echo "the sampler does not start: $(cat $T/ready)"; return 1; }
        sleep 0.05
    done
}
gone() { # process
    i=0
    while kill -0 "$1" 2>/dev/null; do
        i=$((i + 1))
        [ $i -lt 200 ] || return 1
        sleep 0.05
    done
}
end() {
    kill "$pid"
    gone "$pid" || { echo "the sampler does not end when asked to"; return 1; }
    wait "$pid"
    status=$?
    pid=
    [ $status = 0 ] || { echo "the sampler ended with status $status: $(cat $T/ready)"; return 1; }
}

# Each prints what is wrong and gives 1.
files() { # the sampler
    echo 42 >$T/value.1 && echo -5 >$T/value.2 && printf '42\0bad\n' >$T/value.3 && : >$T/value.4 &&
        printf 42 >$T/value.5 && echo 1234567890123456789 >$T/value.6 && echo 999999999999999999 >$T/value.7 && echo 7 >$T/value.8 || return 1
    begin "$1" $$ 10 $T/value.1 $T/value.2 $T/value.3 $T/value.4 $T/value.5 $T/value.6 $T/value.7 $T/value.8 || return 1
    sleep 0.3
    # In the same file, as the system does it, and with one write. The first sample was before
    # this, and the last one is after it.
    printf '8\n' 1<>$T/value.8
    end || return 1
    awk '
        function bad(why) { print why; wrong = 1; exit }
        $1 !~ /^[0-9]+$/ || $2 !~ /^[0-9]+$/ || NF != 10 { bad("line " NR " has another form") }
        $3 != 42 || $4 != -5 || $5 != "-" || $6 != "-" || $7 != "-" || $8 != "-" || $9 "" != "999999999999999999" {
            bad("other values: " $3 " " $4 " " $5 " " $6 " " $7 " " $8 " " $9)
        }
        $10 != 7 && $10 != 8 || $10 + 0 < last { bad("another value: " $10) }
        $2 + 0 < $1 + 0 || $1 + 0 < after { bad("not in the order of time") }
        { after = $2 + 0; last = $10; if (NR == 1) first = $10 }
        END { if (wrong) exit 1; if (first != 7 || last != 8) { print "an old value"; exit 1 } }' $T/samples
}
pause() { # the source of the sampler
    [ "$1" = $T/sampler ] && source=measure/sampler.c || source=$T/fault.c
    # shellcheck disable=SC2086 # several words
    build -O2 -I. "-DSAMPLER=\"$source\"" measure/sampler_test.c $heat -o $T/fault_pause || return 1
    LIMIT=60 programs/limited.sh $T/fault_pause $$ 10 $T/value.1 ${heat:+warning pressure} >$T/samples 2>$T/ready || { cat $T/samples $T/ready; return 1; }
    [ "$(wc -l <$T/samples | tr -d ' ')" = 7 ] || { echo "not seven samples"; return 1; }
    [ -z "$heat" ] || [ "$(cut -d ' ' -f 4 $T/samples | tr '\n' ' ')" = "- - 255 5 5 0 255 " ] || { echo "other warnings: $(cut -d ' ' -f 4 $T/samples | tr '\n' ' ')"; return 1; }
    [ -z "$heat" ] || [ "$(cut -d ' ' -f 5 $T/samples | tr '\n' ' ')" = "0 2 - 255 2 2 0 " ] || { echo "another pressure: $(cut -d ' ' -f 5 $T/samples | tr '\n' ' ')"; return 1; }
}
orphan() { # the sampler
    # The script ends after the sampler began, and before.
    : >$T/ready
    # shellcheck disable=SC2016 # the inner shell expands them.
    sh -c '"$1" $$ 10 "$2/value.1" >"$2/samples" 2>"$2/ready" & echo $! >"$2/pid"; i=0
        until grep -q ready "$2/ready" || [ $i = 200 ]; do i=$((i + 1)); sleep 0.05; done' - "$1" $T
    ready || return 1
    read -r left <$T/pid || return 1
    gone "$left" || { kill -9 "$left"; echo "the sampler stays behind"; return 1; }
    [ -s $T/samples ] || { echo "the sampler wrote nothing"; return 1; }
    # shellcheck disable=SC2016
    begin "$1" "$(sh -c 'echo $$')" 10 $T/value.1 || return 1
    gone "$pid" || { echo "the sampler stays behind if the script had ended before"; return 1; }
    wait "$pid" || { echo "the sampler ended with an error"; return 1; }
    pid=
}
beside() { # the sampler
    begin "$1" $$ 10 $T/value.1 || return 1
    LIMIT=60 programs/limited.sh $T/control >$T/times || { echo "control: status $?"; return 1; }
    end || return 1
    [ "$(tail -1 $T/times)" = $CONTROL ] || { echo "control: another checksum"; return 1; }
    awk 'NF != 3 || $3 != "42" { exit 1 }' $T/samples || { echo "other values of one file"; return 1; }
    got=$(awk -v column=3 -f measure/samples.awk $T/times $T/samples) || { echo "$got"; return 1; }
    # shellcheck disable=SC2086 # three numbers
    set -- $got
    [ "$1" -ge 1 ] || { echo "no sample before the first frame"; return 1; }
    [ "$3" -ge 1 ] || { echo "no sample after the last frame"; return 1; }
    [ "$2" -ge 5 ] || { echo "too few samples in the measured frames"; return 1; }
}
# Runs the steps that are named, and leaves no sampler behind.
steps() { # the sampler, steps
    pid=
    which=$1
    shift
    status=0
    for step in "$@"; do $step "$which" || { status=1; break; }; done
    [ -z "$pid" ] || { kill -9 "$pid"; wait "$pid"; } 2>/dev/null
    return $status
}

why=$(steps $T/sampler files pause orphan beside) || { echo "sampler: $why" >&2; exit 1; }
for wrong in "$$ 0 $T/value.1" "$$ 1001 $T/value.1" "$$ 10x $T/value.1" "$$ 10" "$$ 10 $T/no_such_file" "0 10 $T/value.1" "x 10 $T/value.1"; do
    # shellcheck disable=SC2086 # several words
    if LIMIT=10 programs/limited.sh $T/sampler $wrong >/dev/null 2>$T/ready || ! grep -q '^sampler: ' $T/ready; then
        echo "sampler: takes '$wrong'" >&2
        exit 1
    fi
done

# What is not recorded, and on the Mac the two levels of the heat.
heat() { # the sampler
    [ "$(uname -s)" = Darwin ] && names="warning pressure" || names=""
    # shellcheck disable=SC2086 # two names
    begin "$1" $$ 10 - $T/value.1 $names || return 1
    end || return 1
    awk -v names="$names" '$3 != "-" || $4 != "42" || NF != (names == "" ? 4 : 6) || names != "" && ($5 !~ /^(-|[0-9]+)$/ || $6 !~ /^([0-4]|255)$/) { bad = 1 } END { exit bad || NR < 2 }' $T/samples || { echo "other values of the heat: $(head -1 $T/samples | cut -d ' ' -f 3-)"; return 1; }
}
why=$(steps $T/sampler heat) || { echo "sampler: $why" >&2; exit 1; }

fault() { # the step that must fail, what it must say, sed script
    sed "$3" measure/sampler.c >$T/fault.c || exit 1
    if cmp -s measure/sampler.c $T/fault.c; then echo "nothing changed: $3" >&2; exit 1; fi
    # shellcheck disable=SC2086 # several words
    build -O2 -Wno-error $T/fault.c $heat -o $T/fault 2>/dev/null || { echo "not built: $3" >&2; exit 1; }
    if why=$(steps $T/fault "$1"); then echo "not found: $3" >&2; exit 1; fi
    case $why in "$2"*) ;; *) echo "found for another reason: $3: $why" >&2; exit 1 ;; esac
}
long='s/= {pause \/ 1000/= {1000/' # one pause is then longer than the whole test
fault files 'other values: 42 -5 0' 's/return MISSING;/return 0;/'
fault files 'other values: 42 -5 42 - 42' "s/|| i != n - 1 || text\[i\] != '.n'//"
fault files 'other values: 42 -5 0' 's/printf(" -")/printf(" 0")/'
fault files 'an old value' 's/ = value(file\[k\])/ = count ? samples[0].value[k] : value(file[k])/'
fault heat 'other values of the heat' 's/from == NOTHING ? MISSING/from == NOTHING ? 0/'
[ -z "$heat" ] || fault pause 'other warnings: - - - 5 5 0 0 ' 's/changed ? UNKNOWN/0 ? UNKNOWN/'
[ -z "$heat" ] || fault pause 'other warnings: - - 255 5 255 0 255 ' 's/last > 0 ? last/0 ? last/'
[ -z "$heat" ] || fault pause 'another pressure: 0 2 - 0 2 0 0 ' 's/^    return level > 0/    return what == PRESSURE || level > 0/'
[ -z "$heat" ] || fault pause 'another pressure: 0 2 2 255 2 2 0 ' 's/if (what == PRESSURE && level == MISSING)/if (0)/'
fault pause 'another pause' 's/pause % 1000 \* 1000000/1000000/'
fault files 'the sampler does not end when asked to' 's/, stopped = 1;/;/'
fault orphan 'the sampler stays behind' 's/ \&\& !kill((pid_t)process, 0)//'
fault beside 'other values of one file' 's/ = value(file\[k\])/ = files == 1 ? 0 : value(file[k])/'
fault beside 'no sample before the first frame' 's/(FRAME_CLOCK/(CLOCK_REALTIME/'
fault beside 'no sample after the last frame' "$long; s/^        read_all();//; s/^    read_all(); .*//"
fault beside 'too few samples in the measured frames' "$long"
echo "the control and the sampler as expected"
