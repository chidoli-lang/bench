#!/bin/sh
# Computes the figures of an attempt and says whether it was steady:
#   measure/evaluate.sh DIRECTORY LIST SEED REFERENCE
# LIST is that of the attempt. Its programs must be those of measure/programs.sh for the system in DIRECTORY/system.txt, with the checksums of
# workloads/checksums.txt, and the order of the runs must be the one that SEED gives. REFERENCE is the
# median of the control from the test of the machine, in nanoseconds. DIRECTORY gets
#   cores.txt     on the Mac, one line for each run: round, workload, program, which share of its time it was on the
#                 fast cores, in percent, and the mean clock rate there in kHz, by what start_mac.c wrote
#   runs.txt      one line for each run: round, workload, program, and what figures.sh prints
#   programs.txt  one line for each program: its figures, each with the lowest and highest
#   pairs.txt     for two programs of one table, whether they are told apart
#   verdict.txt   "steady", or "unsteady" and every reason
D=$1 LIST=$2 SEED=$3 REFERENCE=$4
fail() { echo "$1" >&2; exit 1; }
[ ! -e "$D/broken_off.txt" ] || fail "$D was broken off"
CONTROL=$(sed -n 's/^CONTROL=//p' measure/test.sh)
rounds=$(sed -n 's/^rounds \([0-9]*\).*/\1/p' measure/limits.txt)
system=$(cat "$D/system.txt") || fail "no system"
measure/programs.sh "$system" >"$D/programs_wanted.txt" || fail "no system"
[ -s "$LIST" ] && [ -n "$CONTROL" ] && [ -n "$rounds" ] || fail "no list, control or rounds"
# The tests of this script have programs of their own.
[ "$MADE" ] || awk '
    FNR == 1 { file++ }
    file == 1 { sum[$1] = $2 ""; next }
    { w = $1; sub(/_same_hash$/, "", w); print $1, $2, sum[w] }' workloads/checksums.txt "$D/programs_wanted.txt" >"$D/must_run.txt" || exit 1
[ "$MADE" ] || cut -d ' ' -f 1,2,4 "$LIST" | cmp -s - "$D/must_run.txt" || fail "the list is not that of measure/programs.sh"
awk -v seed="$SEED" -v rounds="$rounds" -f measure/order.awk "$LIST" | cmp -s - "$D/order.txt" || fail "another order than that of the seed"
awk -v control="$CONTROL" '$1 != r { r = $1; print r, "control control control", control } { print $1, $2, $3, $2 "." $3, $5 }' "$D/order.txt" >"$D/all_runs.txt" || exit 1
while read -r r w n file checksum; do
    line=$(measure/figures.sh "$D/r$r" "$file" "$checksum") || fail "no figures: round $r, $file"
    echo "$r $w $n $line"
done <"$D/all_runs.txt" >"$D/runs.txt" || exit 1
[ "$system" != Darwin ] || while read -r r w n file _; do
    awk -v run="$r $w $n" '
        NR > 1 { bad = 1; exit }
        $0 == "- - - -" { print run, "- -"; next }
        !/^[0-9]+ [0-9]+ [0-9]+ [0-9]+$/ || $1 + 0 == 0 || $3 + 0 == 0 || $2 + 0 > $1 + 0 || $4 + 0 > $3 + 0 || ($2 + 0 == 0) != ($4 + 0 == 0) { bad = 1; exit }
        { printf "%s %.1f %s\n", run, 100 * $2 / $1, ($2 > 0 ? sprintf("%.0f", 1e6 * $4 / $2) : "-") } END { exit bad || !NR }' "$D/r$r/$file.end.cores" || fail "not known on which cores: round $r, $file"
done <"$D/all_runs.txt" >"$D/cores.txt" || exit 1
# shellcheck disable=SC2046 # one file or none
awk -v on="$system" -v reference="$REFERENCE" -v D="$D" -f measure/evaluate.awk measure/limits.txt $([ "$system" != Darwin ] || echo "$D/cores.txt") "$D/runs.txt" && cat "$D/verdict.txt"
