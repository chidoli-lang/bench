#!/bin/sh
# Writes the lists of messages for `orders` with one size, 64 or 4096, into a directory as
# <size>_<list>. OUT names the directory with the programs of reference/build.sh.
cd "$(dirname "$0")/.." || exit 1
[ $# = 2 ] || { echo "usage: $0 SIZE DIRECTORY" >&2; exit 2; }
size=$1 L=$2 O=${OUT:-out/reference}
# One order is left at the end; the book becomes full, loses a quarter, and becomes
# full again. Nothing can be filled any more, since cash is at its limit.
{ cat reference/lists/orders_limits.txt && awk -v n="$size" 'BEGIN {
    for (i = 1; i < n; i++) print "ADD " 1000 + i " 1 1"
    for (i = 1; i <= n / 4; i++) print "CANCEL " 1000 + 3 * i
    for (i = 1; i <= n / 4; i++) print "ADD " 900000 - i " 1 1"
}'; } >"$L/${size}_limits" || exit 1
for parts in 2_4 5_6 7_7 8_8; do
    "$O/orders_cases" "$size" ${parts%_*} ${parts#*_} >"$L/${size}_cases_$parts" || exit 1
done
for seed in 1 2; do "$O/orders_$size" messages $seed 50 >"$L/${size}_seed_$seed" || exit 1; done
