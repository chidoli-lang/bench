#!/bin/sh
# Runs one program once and keeps its raw data; it prints no times.
#   measure/run.sh DIRECTORY NAME PROGRAM CHECKSUM PAUSE
# DIRECTORY gets NAME.frames, the output of the program; NAME.end, its status and largest memory;
# NAME.samples, those of the sampler, and NAME.sampler, its messages. With PAUSE 0 there is no sampler.
# The program begins the same time after this script, with and without a sampler.
# With REHEARSAL the output of the program is checked but never written to a file, nor are its memory
# and the samples.
# From the environment: TOOLS, the directory of start and the sampler; CORE for the program,
# SAMPLER_CORE; CLOCK and TEMPERATURE, the files of the system with the clock rate of CORE and with the
# temperature.
D=$1 n=$2 program=$3 checksum=$4 pause=$5
sampler=""
stop_sampler() { # the status is that of the sampler, or 1 if it had to be killed
    p=$sampler sampler=""
    kill "$p" 2>/dev/null
    i=0
    while kill -0 "$p" 2>/dev/null; do
        i=$((i + 1))
        [ $i -lt 200 ] || { kill -9 "$p"; wait "$p"; return 1; }
        sleep 0.05
    done
    wait "$p"
}
trap '[ -z "$sampler" ] || stop_sampler' EXIT
trap 'exit 1' HUP INT TERM
fail() { echo "$n: $1" >&2; exit 1; }
if [ "$pause" != 0 ]; then
    [ "$REHEARSAL" ] && samples=/dev/null || samples=$D/$n.samples
    taskset -c "$SAMPLER_CORE" "$TOOLS/sampler" $$ "$pause" "$CLOCK" "$TEMPERATURE" >"$samples" 2>"$D/$n.sampler" &
    sampler=$!
fi
sleep 0.3
if [ "$pause" != 0 ]; then
    i=0
    until grep -q ready "$D/$n.sampler"; do
        i=$((i + 1))
        [ $i -lt 200 ] || fail "the sampler does not start: $(cat "$D/$n.sampler")"
        sleep 0.05
    done
fi
if [ "$REHEARSAL" ]; then
    # Only the form and the checksum leave the pipe.
    seen=$("$TOOLS/start" "$CORE" "${LIMIT:-900}" - "$D/$n.end" "$program" | awk '
        NR <= 1050 && $0 ~ /^[0-9]+ [0-9]+$/ { frames++ }
        NR > 1050 { last = last $0 }
        END { print frames + 0, last }')
    read -r status _ <"$D/$n.end" || fail "not started"
    [ "$status" = 0 ] || fail "status $status"
    [ "$seen" = "1050 $checksum" ] || fail "the output is not 1,050 frames and the checksum $checksum"
else
    "$TOOLS/start" "$CORE" "${LIMIT:-900}" "$D/$n.frames" "$D/$n.end" "$program" || fail "not started"
fi
[ -z "$sampler" ] || stop_sampler || fail "the sampler ended with an error: $(cat "$D/$n.sampler")"
[ -z "$REHEARSAL" ] || exit 0
why=$(measure/valid.sh "$D" "$n" "$checksum") || { echo "$why" >&2; exit 1; }
[ "$pause" = 0 ] || awk -v column=3 -f measure/samples.awk "$D/$n.frames" "$D/$n.samples" >/dev/null || fail "samples of another form"
