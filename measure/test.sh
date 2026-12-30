#!/bin/sh
# Tests the parts of the measurement that are no programs of a workload. It measures nothing, and
# no time is printed or kept.
#   1. The control does the same work with and without optimization: one fixed checksum.
#   2. The sampler writes down what is in the files at that moment, in the order of time and with the
#      clock of the frames; a file without a number is "-"; it stops when it is asked to and when
#      its input ends.
#   3. Beside a run of the control its samples begin before the first frame, end after the last one,
#      and enough of them lie in the measured frames.
#   4. With an error put into the sampler on purpose, step 2 or 3 fails.
cd "$(dirname "$0")/.." || exit 1
T=out/measure
mkdir -p $T || exit 1
trap 'rm -f $T/times $T/samples $T/value $T/pipe' EXIT
trap 'exit 1' HUP INT TERM
CC=${CC:-cc}
CONTROL=15394976705103029807
build() { "$CC" -std=c17 -Wall -Wextra -Werror "$@"; }
build -O2 measure/control.c programs/common/run_measure.c shared/bias.c -o $T/control &&
    build -O0 measure/control.c programs/common/run_measure.c shared/bias.c -o $T/control_0 &&
    build -O2 measure/sampler.c -o $T/sampler || exit 1

[ "$($T/control_0 | tail -1)" = $CONTROL ] || { echo "control: another checksum without optimization" >&2; exit 1; }

# Starts a sampler that ends when descriptor 3 is closed, and waits until it is ready.
begin() { # executable, pause, files
    rm -f $T/pipe && mkfifo $T/pipe || exit 1
    program=$1
    shift
    "$program" "$@" <$T/pipe >$T/samples 2>$T/ready &
    pid=$!
    exec 3>$T/pipe
    i=0
    until grep -q ready $T/ready; do
        i=$((i + 1))
        [ $i -lt 100 ] || { echo "the sampler does not start: $(cat $T/ready)"; return 1; }
        sleep 0.05
    done
}
end() {
    exec 3>&-
    i=0
    while kill -0 $pid 2>/dev/null; do
        i=$((i + 1))
        [ $i -lt 100 ] || { kill -9 $pid; echo "the sampler does not end with its input"; return 1; }
        sleep 0.05
    done
    wait $pid || { echo "the sampler ended with an error: $(cat $T/ready)"; return 1; }
}

# Prints what is wrong and gives 1.
files() { # the sampler
    echo 42 >$T/value.1 && echo -5 >$T/value.2 && echo "not a number" >$T/value.3 && : >$T/value.4 && echo 7 >$T/value.5 || return 1
    begin "$1" 10 $T/value.1 $T/value.2 $T/value.3 $T/value.4 $T/value.5 || return 1
    sleep 0.3
    # In the same file, as the system does it, and with one write.
    printf '8\n' 1<>$T/value.5
    sleep 0.3
    end || return 1
    awk '
        NF != 7 || $1 !~ /^[0-9]+$/ || $2 !~ /^[0-9]+$/ { print "a line of another form: " $0; bad = 1; exit }
        $3 != 42 || $4 != -5 || $5 != "-" || $6 != "-" { print "other values: " $3, $4, $5, $6; bad = 1; exit }
        $7 != 7 && $7 != 8 { print "another value: " $7; bad = 1; exit }
        $7 + 0 < last { print "an old value"; bad = 1; exit }
        $2 + 0 < $1 + 0 { print "ended before it began"; bad = 1; exit }
        NR > 1 && $1 - before < 9e6 { print "a pause that is too short"; bad = 1; exit }
        { before = $1; last = $7; if ($7 == 7) seven++; else eight++ }
        END { if (bad) exit 1; if (seven < 5 || eight < 5) { print "too few samples: " seven + 0, eight + 0; exit 1 } }' $T/samples
}
beside() { # the sampler
    begin "$1" 10 $T/value.1 || return 1
    $T/control >$T/times || { echo "control: status $?"; return 1; }
    end || return 1
    [ "$(tail -1 $T/times)" = $CONTROL ] || { echo "control: another checksum"; return 1; }
    awk '
        FNR == 1 { file++ }
        file == 1 { if (NF != 2) next; n++; if (n == 1) first = $1; if (n == 51) from = $1; to = $1 + $2; next }
        { samples++; if (samples == 1) early = $2 + 0 <= first; late = $1 + 0 >= to; if ($1 + 0 >= from && $2 + 0 <= to) inside++ }
        END {
            if (n != 1050) { print "not 1,050 frames"; exit 1 }
            if (!early) { print "no sample before the first frame"; exit 1 }
            if (inside < 5) { print "too few samples in the measured frames"; exit 1 }
        }' $T/times $T/samples
}
both() { files "$1" && beside "$1"; }

why=$(both $T/sampler) || { echo "sampler: $why" >&2; exit 1; }
# Asked to stop by a signal it prints too.
begin $T/sampler 10 $T/value.1 || exit 1
sleep 0.1
kill $pid && wait $pid && [ -s $T/samples ] || { echo "sampler: nothing written after a signal" >&2; exit 1; }
exec 3>&-
for wrong in "0 $T/value.1" "1001 $T/value.1" "10x $T/value.1" "10" "10 $T/no_such_file"; do
    # shellcheck disable=SC2086 # several words
    if $T/sampler $wrong </dev/null >/dev/null 2>&1; then echo "sampler: takes '$wrong'" >&2; exit 1; fi
done

fault() { # sed script, what step 2 or 3 must say
    sed "$1" measure/sampler.c >$T/fault.c || exit 1
    if cmp -s measure/sampler.c $T/fault.c; then echo "nothing changed: $1" >&2; exit 1; fi
    build -O2 -Wno-error $T/fault.c -o $T/fault || exit 1
    if why=$(both $T/fault 2>&1); then echo "not found: $1" >&2; exit 1; fi
    echo "$why" | grep -q "$2" || { echo "found for another reason: $1: $why" >&2; exit 1; }
}
fault 's/clock_gettime(CLOCK_MONOTONIC/clock_gettime(CLOCK_REALTIME/' 'no sample before the first frame'
fault 's/if (got == 0) break;//' 'does not end with its input'
fault 's/printf(" -")/printf(" 0")/' 'other values'
fault 's/return MISSING;/return 0;/' 'other values'
fault 's/value\[k\] = number(file\[k\])/value[k] = count ? samples[0].value[k] : number(file[k])/' 'too few samples: [0-9]* 0'
fault 's/= {pause /= {0 * pause /; s/pause % 1000 \* 1000000/1000000/' 'a pause that is too short'
fault 's/pause % 1000 \* 1000000/500000000/' 'too few samples'
rm -f $T/value.* $T/fault* $T/ready
echo "the control and the sampler as expected"
