#!/bin/sh
# Runs one program once and keeps its raw data; it prints no times.
#   measure/run.sh DIRECTORY NAME PROGRAM CHECKSUM PAUSE
# DIRECTORY gets NAME.frames, the output of the program; NAME.end, its status and largest memory;
# NAME.samples, those of the sampler, and NAME.sampler, its messages; and NAME.stat, what the system
# counts for each processor (/proc/stat, or counts_mac.c) before and after the run. With PAUSE 0 there is no sampler.
# The program begins 0.3 seconds after the sampler, or after this script would have begun one. A sampler
# that is not ready by then is begun again, so no program gets a longer rest.
# With REHEARSAL the output of the program is checked, but nothing is written that tells how long it
# ran or how much memory it used; its files have the name "rehearsal", one after the other.
# From the environment: TOOLS, the directory of start and the sampler; CORE for the program,
# SAMPLER_CORE; CLOCK and TEMPERATURE, the files of the system with the clock rate of CORE and with the
# temperature. On the Mac nothing is bound to a core, so CORE is "any" and SAMPLER_CORE is not used; CLOCK and
# TEMPERATURE are "-", not recorded, and the sampler reads the thermal warning and pressure of the system.
# There NAME.end.cores says on which cores the program ran.
D=$1 n=$2 program=$3 checksum=$4 pause=$5
sampler=""
if [ "$(uname -s)" = Darwin ]; then
    on() { shift; exec "$@"; }
    heat="warning pressure"
    counts() { "$TOOLS/counts"; }
else
    on() { exec taskset -c "$@"; }
    heat="- -"
    counts() { grep '^cpu' /proc/stat; }
fi
stop_sampler() { # the status is that of the sampler, or 1 if it had ended before or had to be killed
    p=$sampler sampler=""
    kill "$p" 2>/dev/null || { wait "$p"; return 1; }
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
if [ "$REHEARSAL" ]; then file=$D/rehearsal samples=/dev/null; else file=$D/$n samples=$D/$n.samples; fi
tries=0
while :; do
    : >"$file.sampler"
    if [ "$pause" != 0 ]; then
        # shellcheck disable=SC2086 # two words
        on "$SAMPLER_CORE" "$TOOLS/sampler" $$ "$pause" "$CLOCK" "$TEMPERATURE" $heat >"$samples" 2>>"$file.sampler" &
        sampler=$!
    else
        echo ready >"$file.sampler"
    fi
    sleep 0.3
    ! grep -q ready "$file.sampler" || break
    stop_sampler
    tries=$((tries + 1))
    [ $tries -lt 20 ] || fail "the sampler does not start: $(cat "$file.sampler")"
done
if [ "$REHEARSAL" ]; then
    # Only the status, the form and the checksum leave the pipe.
    seen=$({ "$TOOLS/start" $$ "$CORE" "${LIMIT:-900}" - - "$program"; echo "status $?"; } | awk '
        /^status / { status = $2; next }
        NR <= 1050 && $0 ~ /^[0-9]+ [0-9]+$/ { frames++; next }
        { last = last $0 }
        END { print status, frames + 0, last }')
    case $seen in "0 "*) ;; *) fail "status ${seen%% *}" ;; esac
    [ "$seen" = "0 1050 $checksum" ] || fail "the output is not 1,050 frames and the checksum $checksum"
else
    counts >"$file.stat" || fail "no counts"
    "$TOOLS/start" $$ "$CORE" "${LIMIT:-900}" "$file.frames" "$file.end" "$program" || fail "not started"
    counts >>"$file.stat" || fail "no counts"
fi
[ -z "$sampler" ] || stop_sampler || fail "the sampler ended too early or with an error: $(cat "$file.sampler")"
[ -z "$REHEARSAL" ] || exit 0
[ "$pause" = 0 ] && alone=alone || alone=""
why=$(measure/valid.sh "$D" "$n" "$checksum" "$alone") || { echo "$why" >&2; exit 1; }
