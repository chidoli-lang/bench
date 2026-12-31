#!/bin/sh
# How much of a frame of `sprites` is the drawing function (METHOD.md, rule 3): one run of each program,
# separate from the attempts, linked with programs/common/run_draw.c.
#   measure/drawing.sh DIRECTORY LIST SEED PAUSE
# LIST is that of measure/list.sh with "draw" and must have every program of sprites. They run in the order
# that SEED gives, order.txt. DIRECTORY gets the raw data, NAME.draws with the time of each
# call among them, and result.txt with a line for each program: workload, name, and what drawing.awk
# prints. The sampler runs beside each, with PAUSE. Before each run and after the last one the machine must be as it was.
# With REHEARSAL nothing is kept but the names of the programs that ran as expected.
D=$1 LIST=$2 SEED=$3 PAUSE=$4
mkdir "$D" || exit 1
fail() { echo "$1" >&2; exit 1; }
still() {
    kill -0 "$PPID" 2>/dev/null || fail "the script that began this is gone"
    ${MACHINE:-measure/machine.sh still} >"$D/machine.txt" 2>&1 || { cat "$D/machine.txt" >&2; exit 1; }
}
[ -s "$LIST" ] || fail "no list"
# The tests of this script have programs of their own.
measure/programs.sh >"$D/programs.txt" || exit 1
[ "$MADE" ] || sed -n "s/^sprites .*/& $(sed -n 's/^sprites //p' workloads/checksums.txt)/p" "$D/programs.txt" >"$D/must_run.txt" || exit 1
# Each has the file with its own name, since all have the same checksum.
[ "$MADE" ] || awk 'NR == 1 { d = $3; sub(/[^\/]*$/, "", d) } { print $1, $2, ($3 == d $1 "." $2 ? $4 : "another file") }' "$LIST" | cmp -s - "$D/must_run.txt" || fail "the list has not the programs of sprites that measure/programs.sh names"
order=$(awk -v seed="$SEED" -v rounds=1 -f measure/order.awk "$LIST") || fail "$order"
echo "$order" >"$D/order.txt" || exit 1
while read -r _ w n file checksum <&4; do
    still
    if [ "$REHEARSAL" ]; then
        # The numbers are counted and nothing that the program says is shown, since it could be a time.
        got=$({ measure/run.sh "$D" "$w.$n" "$file" "$checksum" "$PAUSE" </dev/null; echo "status $?"; } 2>&1 | awk '
            $0 == "status 0" { right = 1; next }
            /^[0-9]+$/ { calls++; if (calls > 50 && $0 + 0 == 0) other++; next }
            { other++ }
            END { print right + 0, calls + 0, other + 0 }')
        [ "$got" = "1 1050 0" ] || fail "$w $n: whether it ran, its calls and its other lines: $got, and must be 1 1050 0"
        echo "$w $n"
        continue
    fi
    measure/run.sh "$D" "$w.$n" "$file" "$checksum" "$PAUSE" </dev/null 2>"$D/$w.$n.draws" || fail "$w $n: $(grep -v '^[0-9]*$' "$D/$w.$n.draws")"
    line=$(awk -f measure/drawing.awk "$D/$w.$n.frames" "$D/$w.$n.draws") || fail "$w $n: $line"
    echo "$w $n $line"
done 4<"$D/order.txt" >"$D/result.txt" || exit 1
[ "$(wc -l <"$D/result.txt")" = "$(wc -l <"$LIST")" ] || fail "not one result for each program"
still
