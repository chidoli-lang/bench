#!/bin/sh
# The cost of reading the clock: measure/clock.sh DIRECTORY
# clock.c runs ten times, without the sampler. DIRECTORY gets the raw data, runs.txt with the median and the
# 99th percentile of each run in nanoseconds, and result.txt with one line: the median of the ten
# medians with the lowest and the highest, then the same of the percentiles.
# Before each run and after the last one the machine must be as it was.
D=$1
# The result of one number, 0, by run_measure.c.
CHECKSUM=12638153115695167455
mkdir "$D" || exit 1
still() {
    kill -0 "$PPID" 2>/dev/null || { echo "the script that began this is gone" >&2; exit 1; }
    ${MACHINE:-measure/machine.sh still} >"$D/machine.txt" 2>&1 || { cat "$D/machine.txt" >&2; exit 1; }
}
for i in 1 2 3 4 5 6 7 8 9 10; do
    still
    REHEARSAL="" measure/run.sh "$D" "clock$i" "$TOOLS/clock" $CHECKSUM 0 </dev/null && line=$(measure/figures.sh "$D" "clock$i" $CHECKSUM alone) || exit 1
    echo "$line" | cut -d ' ' -f 1,2
done >"$D/runs.txt" || exit 1
still
awk '
    { for (i = 1; i <= 2; i++) { for (m = NR; m > 1 && v[i, m - 1] > $i + 0; m--) v[i, m] = v[i, m - 1]; v[i, m] = $i + 0 } }
    END {
        if (NR != 10) exit 1
        for (i = 1; i <= 2; i++) printf "%.15g %.15g %.15g%s", (v[i, 5] + v[i, 6]) / 2, v[i, 1], v[i, 10], i == 1 ? " " : "\n"
    }' "$D/runs.txt" >"$D/result.txt"
