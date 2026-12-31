#!/bin/sh
# Whether a run is valid: measure/valid.sh DIRECTORY NAME CHECKSUM [alone]
# It ended with status 0 and used memory, and its output is 1,050 frames and the checksum. The sampler
# wrote its lines in full, with a clock rate above 0 or "-", and there is a sample before the first
# frame and one after the last; with "alone" there was no sampler. If not, it prints why and its status is 1.
D=$1 n=$2 checksum=$3
fail() { echo "$n: $1"; exit 1; }
[ "$(wc -l <"$D/$n.end" | tr -d ' ')" = 1 ] || fail "no status"
read -r status memory more <"$D/$n.end" || fail "no status"
[ "$status" = 0 ] || fail "status $status"
case $memory/$more in *[!0-9]*/* | /* | 0/* | */?*) fail "no memory" ;; esac
awk -v want="$checksum" '
    NR <= 1050 && $0 !~ /^[0-9]+ [0-9]+$/ || NR > 1050 && $0 "" != want "" { bad = 1; exit }
    END { exit bad || NR != 1051 }' "$D/$n.frames" || fail "the output is not 1,050 frames and the checksum $checksum"
[ "$4" != alone ] || exit 0
awk '$0 !~ /^[0-9]+ [0-9]+ (-|[1-9][0-9]*) (-|-?[0-9]+) (-|[0-9]+) (-|[0-9]+)$/ { bad = 1; exit } END { exit bad || !NR }' "$D/$n.samples" || fail "samples of another form"
# The first column has a number in every sample.
seen=$(awk -v column=1 -f measure/samples.awk "$D/$n.frames" "$D/$n.samples") || fail "samples of another form"
case $seen in 0\ * | *\ 0) fail "no sample before the first frame or after the last" ;; esac
