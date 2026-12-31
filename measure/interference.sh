#!/bin/sh
# The test of the machine of METHOD.md: the control ten times with the sampler and ten times without
# it, in random order, after the warm-up of warm_up.sh, whose raw data are in DIRECTORY/warm_up.
#   measure/interference.sh DIRECTORY SEED PAUSE
# Before each run and after the last one the machine must be as it was.
# DIRECTORY/medians.txt gets the median of each run, and DIRECTORY/result.txt one line: accepted or
# refused, the median of the ten with the sampler, which is then the reference, and that of the others.
D=$1 SEED=$2 PAUSE=$3
CONTROL=$(sed -n 's/^CONTROL=//p' measure/test.sh)
[ -n "$CONTROL" ] || exit 1
mkdir "$D" "$D/warm_up" || exit 1
# shellcheck source=measure/warm_up.sh
. measure/warm_up.sh
for i in 1 2 3 4 5 6 7 8 9 10; do echo "with $i"; echo "without $i"; done >"$D/list.txt"
awk -v seed="$SEED" -v rounds=1 -f measure/order.awk "$D/list.txt" >"$D/order.txt" || exit 1
still() {
    kill -0 "$PPID" 2>/dev/null || { echo "the script that began this is gone" >&2; exit 1; }
    ${MACHINE:-measure/machine.sh still} >"$D/machine.txt" 2>&1 || { cat "$D/machine.txt" >&2; exit 1; }
}
warm_run() {
    still
    REHEARSAL="" measure/run.sh "$D/warm_up" "$1" "$TOOLS/control" "$CONTROL" "$PAUSE" </dev/null || exit 1
}
warm_up warm_run || { echo "$warm_why" >&2; exit 1; }
while read -r _ kind i <&4; do
    still
    [ "$kind" = with ] && pause=$PAUSE alone="" || pause=0 alone=alone
    REHEARSAL="" measure/run.sh "$D" "$kind$i" "$TOOLS/control" "$CONTROL" "$pause" </dev/null && line=$(measure/figures.sh "$D" "$kind$i" "$CONTROL" "$alone") || exit 1
    echo "$kind ${line%% *}"
done 4<"$D/order.txt" >"$D/medians.txt" || exit 1
still
awk -f measure/interference.awk measure/limits.txt "$D/medians.txt" >"$D/result.txt"
