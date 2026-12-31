#!/bin/sh
# One attempt of METHOD.md, "One measurement":
#   measure/attempt.sh DIRECTORY LIST SEED PAUSE
# LIST has a line for each program: workload, name, file, checksum. The order of the runs is in
# DIRECTORY/order.txt before the first one begins; the raw data of round 1 are in DIRECTORY/r1, and
# so on. Before round 1 comes the warm-up of warm_up.sh, whose raw data are in DIRECTORY/warm_up; its runs must be
# valid too. Before every run and after the last one the machine must be as it was, which machine.txt
# records with the time and the load that the system reports. If a run is not valid or the machine
# changes, or the script that began the attempt is gone, the attempt ends there and
# DIRECTORY/broken_off.txt says why. It is an attempt all the same.
# Nothing is ever removed.
D=$1 LIST=$2 SEED=$3 PAUSE=$4
CONTROL=$(sed -n 's/^CONTROL=//p' measure/test.sh)
rounds=${ROUNDS:-$(sed -n 's/^rounds \([0-9]*\).*/\1/p' measure/limits.txt)}
[ -n "$CONTROL" ] && [ -n "$rounds" ] || exit 1
# shellcheck source=measure/warm_up.sh
. measure/warm_up.sh
mkdir "$D" && uname -s >"$D/system.txt" || exit 1
ended="" round="0, the warm-up"
trap '[ -n "$ended" ] || echo "stopped from outside, in round $round" >"$D/broken_off.txt"' EXIT
trap 'exit 1' HUP INT TERM
broken() {
    ended=1
    { echo "round $round:"; cat "$D/messages.txt"; } | tee "$D/broken_off.txt" >&2
    exit 1
}
run() { # name, program, checksum, directory if it is not that of the round
    still
    # A rehearsal keeps the data of the control only.
    case "$1 $4" in "control " | *" warm_up") kept="" ;; *) kept=$REHEARSAL ;; esac
    REHEARSAL=$kept measure/run.sh "$D/${4:-r$round}" "$1" "$2" "$3" "$PAUSE" 2>"$D/messages.txt" </dev/null || broken
}
still() {
    kill -0 "$PPID" 2>/dev/null || { echo "the script that began this is gone" >"$D/messages.txt"; broken; }
    ${MACHINE:-measure/machine.sh still} >"$D/messages.txt" 2>&1 || broken
    # The time from one line to the next is about that of a program.
    [ "$REHEARSAL" ] || echo "$(date -u +%H:%M:%S) as before, load $(uptime | sed 's/.*averages*: *//')" >>"$D/machine.txt"
}
awk -v seed="$SEED" -v rounds="$rounds" -f measure/order.awk "$LIST" >"$D/order.txt" || { cp "$D/order.txt" "$D/messages.txt"; broken; }
mkdir "$D/warm_up" 2>"$D/messages.txt" || broken
warm_run() { run "$1" "$TOOLS/control" "$CONTROL" warm_up; }
warm_up warm_run || { echo "$warm_why" >"$D/messages.txt"; broken; }
while read -r r workload name file checksum <&4; do
    if [ "$r" != "$round" ]; then
        round=$r
        mkdir "$D/r$r" || exit 1
        run control "$TOOLS/control" "$CONTROL"
    fi
    run "$workload.$name" "$file" "$checksum"
done 4<"$D/order.txt"
still
ended=1
