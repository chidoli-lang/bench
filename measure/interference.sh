#!/bin/sh
# The test of the machine of METHOD.md: the control ten times with the sampler and ten times without
# it, in random order.
#   measure/interference.sh DIRECTORY SEED PAUSE
# DIRECTORY/medians.txt gets the median of each run, and DIRECTORY/result.txt one line: accepted or not,
# the median of the ten with the sampler, which is then the reference, and that of the ten without.
D=$1 SEED=$2 PAUSE=$3
CONTROL=$(sed -n 's/^CONTROL=//p' measure/test.sh)
[ -n "$CONTROL" ] && mkdir "$D" || exit 1
for i in 1 2 3 4 5 6 7 8 9 10; do echo "with $i"; echo "without $i"; done >"$D/list.txt"
awk -v seed="$SEED" -v rounds=1 -f measure/order.awk "$D/list.txt" >"$D/order.txt" || exit 1
while read -r _ kind i <&4; do
    [ "$kind" = with ] && pause=$PAUSE || pause=0
    measure/run.sh "$D" "$kind$i" out/measure/control "$CONTROL" "$pause" </dev/null && line=$(measure/figures.sh "$D" "$kind$i") || exit 1
    echo "$kind ${line%% *}"
done 4<"$D/order.txt" >"$D/medians.txt" || exit 1
LC_ALL=C sort -k 1,1 -k 2,2n "$D/medians.txt" | awk '
    FNR == 1 { file++ }
    file == 1 { if ($1 == "machine_percent") most = $2 + 0; next }
    { v[$1, ++n[$1]] = $2 + 0 }
    END {
        if (n["with"] != 10 || n["without"] != 10 || !most) exit 1
        a = (v["with", 5] + v["with", 6]) / 2
        b = (v["without", 5] + v["without", 6]) / 2
        away = a < b ? b - a : a - b
        printf "%s %.15g %.15g\n", away <= (a < b ? a : b) * most / 100 ? "accepted" : "refused", a, b
    }' measure/limits.txt - >"$D/result.txt"
