#!/bin/sh
# Whether the executables of an attempt of measure/compile.sh give the right checksums:
#   measure/built.sh ATTEMPT
# ATTEMPT/r<round>/<workload>.<name>.first is from the source as it is, .changed from that with the
# change of the round. Of executables that are the same byte by byte only one runs.
A=$1
[ -n "$A" ] || exit 2
find "$A" -name '*.first' -o -name '*.changed' | LC_ALL=C sort | xargs sha256sum | awk '
    FNR == NR && FILENAME ~ /checksums/ { sum[$1] = $2 ""; next }
    FILENAME ~ /after_change/ { sum[$1, $2] = $3 ""; next }
    {
        n = split($2, part, "/")
        round = substr(part[n - 1], 2)
        w = part[n]
        sub(/[.].*/, "", w)
        sub(/_same_hash$/, "", w)
        want = $2 ~ /[.]first$/ ? sum[w] : sum[w, round]
        if (want == "") { print "no checksum for " $2 >"/dev/stderr"; exit 1 }
        if (!(($1, want) in seen)) print $2, want
        seen[$1, want] = 1
    }' workloads/checksums.txt workloads/after_change.txt - >"$A/to_run.txt" || exit 1
[ -s "$A/to_run.txt" ] || { echo "no executables" >&2; exit 1; }
# shellcheck disable=SC2016 # the inner shell expands them
xargs -P 8 -n 2 sh -c 'got=$("$0" | tail -n 1); [ "$got" = "$1" ] || { echo "$0: $got and must be $1" >&2; exit 1; }' <"$A/to_run.txt"
