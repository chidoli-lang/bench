#!/bin/sh
# Whether an attempt of measure/compile.sh has every executable, and each gives the right checksum:
#   measure/built.sh ATTEMPT LIST ROUNDS
# LIST has workload and name of each program. ATTEMPT/r<round>/<workload>.<name>.first is from the
# source as it is, .changed from that with the change of the round. Of executables that are the same
# byte by byte only one runs.
A=$1 LIST=$2 ROUNDS=$3
fail() { echo "$1" >&2; exit 1; }
[ "$ROUNDS" -ge 1 ] && [ -s "$LIST" ] || fail "no list or no rounds"
awk -v A="$A" -v rounds="$ROUNDS" '
    FILENAME ~ /checksums/ { sum[$1] = $2 ""; next }
    FILENAME ~ /after_change/ { sum[$1, $2] = $3 ""; next }
    {
        w = $1
        sub(/_same_hash$/, "", w)
        for (r = 1; r <= rounds; r++) {
            if (sum[w] == "" || sum[w, r] == "") exit 1
            f = A "/r" r "/" $1 "." $2
            print f ".first", sum[w]
            print f ".changed", sum[w, r]
        }
    }' workloads/checksums.txt workloads/after_change.txt "$LIST" >"$A/must.txt" || fail "no checksum for a program"
[ "$(wc -l <"$A/must.txt")" -eq $((2 * ROUNDS * $(wc -l <"$LIST"))) ] || fail "not all executables are asked for"
cut -d ' ' -f 1 "$A/must.txt" | xargs sha256sum >"$A/sums.txt" || fail "an executable is missing"
awk '
    NR == FNR { want[$1] = $2 ""; next }
    { n++; if (!(($1, want[$2]) in seen)) print $2, want[$2]; seen[$1, want[$2]] = 1 }
    END { for (f in want) m++; exit n != m }' "$A/must.txt" "$A/sums.txt" >"$A/to_run.txt" || fail "not all executables were read"
# shellcheck disable=SC2016 # the inner shell expands them
xargs -P 8 -n 2 sh -c '
    all=$("$0") || { echo "$0 ends with an error" >&2; exit 1; }
    got=$(printf "%s\n" "$all" | tail -n 1)
    [ "$got" = "$1" ] || { echo "$0: $got and must be $1" >&2; exit 1; }' <"$A/to_run.txt"
