#!/bin/sh
# Prints the figures of one run in one line:
#   measure/figures.sh DIRECTORY NAME
#   median, 99th percentile, memory, number of samples with a clock rate,
#   lowest, median and highest clock rate, lowest, median and highest temperature
# Times are nanoseconds. "-" is not recorded; the clock rates are that if there are fewer samples in
# the measured frames than limits.txt asks for.
D=$1 n=$2
least=$(sed -n 's/^clock_samples \([0-9]*\).*/\1/p' measure/limits.txt)
[ -n "$least" ] || exit 1
values() { # column, how many there must be
    [ -f "$D/$n.samples" ] || { echo "0 - - -"; return; }
    list=$(awk -v list=1 -v column="$1" -f measure/samples.awk "$D/$n.frames" "$D/$n.samples") || return 1
    printf '%s\n' "$list" | LC_ALL=C sort -n | awk -v least="$2" '
        NF { v[++n] = $1 }
        END { if (n < least) print n + 0, "- - -"; else printf "%d %.15g %.15g %.15g\n", n, v[1], (v[int((n + 1) / 2)] + v[int(n / 2) + 1]) / 2, v[n] }'
}
times=$(sed -n 51,1050p "$D/$n.frames" | cut -d ' ' -f 2 | LC_ALL=C sort -n |
    awk '{ v[NR] = $1 } END { if (NR != 1000) exit 1; printf "%.1f %d\n", (v[500] + v[501]) / 2, v[990] }') &&
    clock=$(values 3 "$least") && temperature=$(values 4 1) && read -r _ memory <"$D/$n.end" || exit 1
echo "$times $memory $clock ${temperature#* }"
