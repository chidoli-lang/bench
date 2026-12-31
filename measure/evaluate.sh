#!/bin/sh
# Computes the figures of an attempt and says whether it was steady:
#   measure/evaluate.sh DIRECTORY REFERENCE
# REFERENCE is the median of the control from the test of the machine, in nanoseconds. DIRECTORY gets
#   runs.txt      one line for each run: round, workload, program, and what figures.sh prints
#   programs.txt  one line for each program: its figures, each with the lowest and highest
#   pairs.txt     for two programs of one table, whether they are told apart
#   verdict.txt   "steady", or "unsteady" and every reason
D=$1 REFERENCE=$2
[ ! -e "$D/broken_off.txt" ] || { echo "$D was broken off" >&2; exit 1; }
awk '$1 != r { r = $1; print r, "control control control" } { print $1, $2, $3, $2 "." $3 }' "$D/order.txt" >"$D/all_runs.txt" || exit 1
while read -r r w n file; do
    line=$(measure/figures.sh "$D/r$r" "$file") || { echo "no figures: round $r, $file" >&2; exit 1; }
    echo "$r $w $n $line"
done <"$D/all_runs.txt" >"$D/runs.txt" || exit 1
awk -v reference="$REFERENCE" -v D="$D" -f measure/evaluate.awk measure/limits.txt "$D/runs.txt" && cat "$D/verdict.txt"
