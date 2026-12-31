#!/bin/sh
# One attempt of METHOD.md, "One measurement":
#   measure/attempt.sh DIRECTORY LIST SEED PAUSE
# LIST has a line for each program: workload, name, file, checksum. The order of the runs is in
# DIRECTORY/order.txt before the first one begins; the raw data of round 1 are in DIRECTORY/r1, and
# so on. If a run is not valid or the machine changes, the attempt ends there and
# DIRECTORY/broken_off.txt says why. With REHEARSAL the raw data of a program are emptied at once, so
# that no time is seen. It is an attempt all the same. Nothing is ever removed.
D=$1 LIST=$2 SEED=$3 PAUSE=$4
CONTROL=$(sed -n 's/^CONTROL=//p' measure/test.sh)
rounds=${ROUNDS:-$(sed -n 's/^rounds \([0-9]*\).*/\1/p' measure/limits.txt)}
[ -n "$CONTROL" ] && [ -n "$rounds" ] && mkdir "$D" || exit 1
ended=""
trap '[ -n "$ended" ] || echo "stopped from outside, in round $round" >"$D/broken_off.txt"' EXIT
trap 'exit 1' HUP INT TERM
round=0
broken() {
    ended=1
    { echo "round $round:"; cat "$D/messages.txt"; } | tee "$D/broken_off.txt" >&2
    exit 1
}
awk -v seed="$SEED" -v rounds="$rounds" -f measure/order.awk "$LIST" >"$D/order.txt" || { cp "$D/order.txt" "$D/messages.txt"; broken; }
while read -r r workload name file checksum <&4; do
    if [ "$r" != "$round" ]; then
        round=$r
        ${MACHINE:-measure/machine.sh still} >"$D/messages.txt" 2>&1 || broken
        mkdir "$D/r$r" || exit 1
        measure/run.sh "$D/r$r" control out/measure/control "$CONTROL" "$PAUSE" 2>"$D/messages.txt" || broken
    fi
    measure/run.sh "$D/r$r" "$workload.$name" "$file" "$checksum" "$PAUSE" 2>"$D/messages.txt" </dev/null || broken
    if [ "$REHEARSAL" ]; then
        for kind in frames samples end; do : >"$D/r$r/$workload.$name.$kind"; done
    fi
done 4<"$D/order.txt"
ended=1
