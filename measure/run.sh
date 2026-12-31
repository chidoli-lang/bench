#!/bin/sh
# Runs one program once and keeps its raw data; it prints no times.
#   measure/run.sh DIRECTORY NAME PROGRAM CHECKSUM PAUSE
# DIRECTORY gets NAME.frames, the output of the program; NAME.end, its status and largest memory;
# NAME.samples, those of the sampler, and NAME.sampler, its messages. With PAUSE 0 there is no sampler.
# From the environment: CORE for the program, SAMPLER_CORE, CLOCK and TEMPERATURE, the files of the
# system with the clock rate of CORE and with the temperature.
D=$1 n=$2 program=$3 checksum=$4 pause=$5 O=out/measure
sampler=""
trap '[ -z "$sampler" ] || kill "$sampler" 2>/dev/null' EXIT
trap 'exit 1' HUP INT TERM
fail() { echo "$n: $1" >&2; exit 1; }
if [ "$pause" != 0 ]; then
    taskset -c "$SAMPLER_CORE" $O/sampler $$ "$pause" "$CLOCK" "$TEMPERATURE" >"$D/$n.samples" 2>"$D/$n.sampler" &
    sampler=$!
    i=0
    until grep -q ready "$D/$n.sampler" 2>/dev/null; do
        i=$((i + 1))
        [ $i -lt 200 ] || fail "the sampler does not start: $(cat "$D/$n.sampler")"
        sleep 0.05
    done
fi
$O/start "$CORE" "${LIMIT:-900}" "$D/$n.frames" "$D/$n.end" "$program" || fail "not started"
if [ -n "$sampler" ]; then
    p=$sampler sampler=""
    { kill "$p" && wait "$p"; } || fail "the sampler ended with an error: $(cat "$D/$n.sampler")"
fi
read -r status memory <"$D/$n.end" || fail "no status"
[ "$status" = 0 ] || fail "status $status"
[ "$memory" -gt 0 ] || fail "no memory"
awk -v want="$checksum" '
    NR <= 1050 && $0 !~ /^[0-9]+ [0-9]+$/ || NR > 1050 && $0 "" != want "" { bad = 1; exit }
    END { exit bad || NR != 1051 }' "$D/$n.frames" || fail "the output is not 1,050 frames and the checksum $checksum"
[ "$pause" = 0 ] || awk -v column=3 -f measure/samples.awk "$D/$n.frames" "$D/$n.samples" >/dev/null || fail "samples of another form"
