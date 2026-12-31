#!/bin/sh
# Prints the figures of one run in one line:
#   measure/figures.sh DIRECTORY NAME CHECKSUM
#   median, 99th percentile, memory, number of samples with a clock rate,
#   lowest, median and highest clock rate, lowest, median and highest temperature,
#   highest thermal warning, highest thermal pressure, "-" if it is missing at any moment
# Times are nanoseconds. "-" is not recorded; the clock rates are that if there are fewer samples in
# the measured frames than limits.txt asks for. A run that is not valid has no figures. In the test of
# the machine a run without the sampler has no samples; then the last argument is "alone".
D=$1 n=$2 checksum=$3
fail() { echo "$n: $1" >&2; exit 1; }
why=$(measure/valid.sh "$D" "$n" "$checksum" "$4") || { echo "$why" >&2; exit 1; }
least=$(sed -n 's/^clock_samples \([0-9]*\).*/\1/p' measure/limits.txt)
[ -n "$least" ] || fail "no limit"
# What sort gives must be as many numbers in rising order as it got.
sorted() {
    list=$(cat) || return 1
    result=$(printf '%s\n' "$list" | LC_ALL=C sort -n) || return 1
    [ "$(printf '%s\n' "$list" | wc -l)" -eq "$(printf '%s\n' "$result" | wc -l)" ] && printf '%s\n' "$result" |
        awk 'NF && ($0 !~ /^-?[0-9]+$/ || n++ && $1 + 0 < last) { bad = 1 } { last = $1 + 0 } END { exit bad }' && printf '%s\n' "$result"
}
values() { # column, how many there must be, "covers" for samples.awk or nothing
    list=$(awk -v list=1 -v covers="${3:+1}" -v column="$1" -f measure/samples.awk "$D/$n.frames" "$D/$n.samples") && list=$(printf '%s\n' "$list" | sorted) || return 1
    printf '%s\n' "$list" | awk -v least="$2" '
        NF { v[++n] = $1 }
        END { if (n < least) print n + 0, "- - -"; else printf "%d %.15g %.15g %.15g\n", n, v[1], (v[int((n + 1) / 2)] + v[int(n / 2) + 1]) / 2, v[n] }'
}
times=$(sed -n 51,1050p "$D/$n.frames" | cut -d ' ' -f 2 | sorted) || fail "the times are not sorted"
times=$(printf '%s\n' "$times" | awk '{ v[NR] = $1 } END { if (NR != 1000) exit 1; printf "%.1f %.0f\n", (v[500] + v[501]) / 2, v[990] }') || fail "not 1,000 times"
clock="0 - - -" temperature="0 - - -" warning="0 - - -" pressure="0 - - -"
if [ "$4" != alone ]; then
    clock=$(values 3 "$least") || fail "no samples"
    temperature=$(values 4 1) || fail "no samples"
    warning=$(values 5 1 covers) || fail "no samples"
    pressure=$(values 6 1 covers) || fail "no samples"
    # One that is missing at any moment is not known for the run.
    covered=$(awk -v covers=all -v column=6 -f measure/samples.awk "$D/$n.frames" "$D/$n.samples") || fail "no samples"
    case $covered in *-*) pressure="0 - - -" ;; esac
fi
read -r _ memory <"$D/$n.end" || fail "no memory"
echo "$times $memory $clock ${temperature#* } ${warning##* } ${pressure##* }"
