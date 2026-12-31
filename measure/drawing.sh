#!/bin/sh
# How much of a frame of `sprites` is the drawing function (METHOD.md, rule 3): one run of each program,
# separate from the attempts, linked with programs/common/run_draw.c.
#   measure/drawing.sh DIRECTORY LIST
# LIST is that of measure/list.sh with "draw". DIRECTORY gets the raw data, NAME.draws with the time of each
# call among them, and result.txt with a line for each program: workload, name, and what drawing.awk
# prints. No sampler runs. Before each run and after the last one the machine must be as it was.
# With REHEARSAL nothing is kept but the names of the programs that ran as expected.
D=$1 LIST=$2
mkdir "$D" || exit 1
fail() { echo "$1" >&2; exit 1; }
still() {
    kill -0 "$PPID" 2>/dev/null || fail "the script that began this is gone"
    ${MACHINE:-measure/machine.sh still} >"$D/machine.txt" 2>&1 || { cat "$D/machine.txt" >&2; exit 1; }
}
[ -s "$LIST" ] || fail "no list"
while read -r w n file checksum <&4; do
    still
    if [ "$REHEARSAL" ]; then
        # The numbers are counted and nothing else.
        got=$({ measure/run.sh "$D" "$w.$n" "$file" "$checksum" 0 </dev/null && echo right; } 2>&1 | awk '/^[0-9]+$/ { calls++; next } { print } END { print calls + 0 }' | tr '\n' ' ')
        [ "$got" = "right 1050 " ] || fail "$w $n: $got"
        echo "$w $n"
        continue
    fi
    measure/run.sh "$D" "$w.$n" "$file" "$checksum" 0 </dev/null 2>"$D/$w.$n.draws" || fail "$w $n: $(grep -v '^[0-9]*$' "$D/$w.$n.draws")"
    line=$(awk -f measure/drawing.awk "$D/$w.$n.frames" "$D/$w.$n.draws") || fail "$w $n: $line"
    echo "$w $n $line"
done 4<"$LIST" >"$D/result.txt" || exit 1
still
