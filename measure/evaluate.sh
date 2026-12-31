#!/bin/sh
# Computes the figures of an attempt and says whether it was steady:
#   measure/evaluate.sh DIRECTORY LIST REFERENCE
# LIST is that of the attempt; each program in it must have run once in each round. REFERENCE is the
# median of the control from the test of the machine, in nanoseconds. DIRECTORY gets
#   runs.txt      one line for each run: round, workload, program, and what figures.sh prints
#   programs.txt  one line for each program: its figures, each with the lowest and highest
#   pairs.txt     for two programs of one table, whether they are told apart
#   verdict.txt   "steady", or "unsteady" and every reason
D=$1 LIST=$2 REFERENCE=$3
fail() { echo "$1" >&2; exit 1; }
[ ! -e "$D/broken_off.txt" ] || fail "$D was broken off"
CONTROL=$(sed -n 's/^CONTROL=//p' measure/test.sh)
rounds=$(sed -n 's/^rounds \([0-9]*\).*/\1/p' measure/limits.txt)
[ -s "$LIST" ] && [ -n "$CONTROL" ] && [ -n "$rounds" ] || fail "no list, control or rounds"
awk -v rounds="$rounds" '{ for (r = 1; r <= rounds; r++) print r, $0 }' "$LIST" | LC_ALL=C sort >"$D/must_run.txt"
LC_ALL=C sort "$D/order.txt" | cmp -s - "$D/must_run.txt" || fail "not every program of the list ran once in each round"
awk -v control="$CONTROL" '$1 != r { r = $1; print r, "control control control", control } { print $1, $2, $3, $2 "." $3, $5 }' "$D/order.txt" >"$D/all_runs.txt" || exit 1
while read -r r w n file checksum; do
    line=$(measure/figures.sh "$D/r$r" "$file" "$checksum") || fail "no figures: round $r, $file"
    echo "$r $w $n $line"
done <"$D/all_runs.txt" >"$D/runs.txt" || exit 1
awk -v reference="$REFERENCE" -v D="$D" -f measure/evaluate.awk measure/limits.txt "$D/runs.txt" && cat "$D/verdict.txt"
