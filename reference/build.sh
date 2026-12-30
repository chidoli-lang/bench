#!/bin/sh
# Builds the reference programs into out/reference/ and compares what they print
# with the files in workloads/. reference/check.sh tests more with them.
# With -s they stop at undefined behavior (slower).
cd "$(dirname "$0")/.." || exit 1
O=out/reference
rm -rf $O && mkdir -p $O/print || exit 1
F="-std=c17 -O2 -ffp-contract=off -Wall -Wextra -Werror"
[ "${1:-}" = -s ] && F="$F -fsanitize=undefined,address -fno-sanitize-recover=all"
# shellcheck disable=SC2086 # F holds several options.
one() { # name, source, more arguments
    n=$1; s=$2; shift 2
    ${CC:-cc} $F "$@" "reference/$s.c" shared/bias.c -o "$O/$n" &&
        c=$("$O/$n") && echo "$n $c" >"$O/print/$n"
}
# shellcheck disable=SC2086
hash() {
    ${CC:-cc} $F "reference/$1.c" ${2:+"$2"} ${3:+"$3"} -o "$O/$1" && "$O/$1" >"$O/$1.txt"
}
# shellcheck disable=SC2086
tools() {
    ${CC:-cc} $F reference/orders_cases.c -o $O/orders_cases &&
        ${CC:-cc} $F reference/orders_states.c -o $O/orders_states &&
        ${CC:-cc} $F reference/compare_rects.c -o $O/compare_rects &&
        ${CC:-cc} $F -DSPRITES_RECORD reference/sprites.c shared/sprites_draw.c shared/bias.c -o $O/sprites_record
}
pids=
one spawn spawn & pids="$pids $!"
one particles_columns particles_columns & pids="$pids $!"
one maps maps & pids="$pids $!"
one particles_lanes particles_lanes & pids="$pids $!"
one sprites sprites shared/sprites_draw.c & pids="$pids $!"
one orders_64 orders -DCAPACITY=64 shared/orders_messages.c & pids="$pids $!"
one orders_4096 orders -DCAPACITY=4096 shared/orders_messages.c & pids="$pids $!"
for size in 64 4096; do # for reference/check.sh, which compares them with the two above
    one orders_${size}_quick orders -DCAPACITY=$size -DORDERS_QUICK shared/orders_messages.c & pids="$pids $!"
done
hash maps_hash & pids="$pids $!"
hash maps_hash_quality & pids="$pids $!"
# It changes the rounding mode, which a compiler must be told.
hash floats -lm -frounding-math & pids="$pids $!"
tools & pids="$pids $!"
bad=0
for p in $pids; do wait "$p" || bad=1; done
[ $bad = 0 ] || { echo 'a program was not built or failed' >&2; exit 1; }
for size in 64 4096; do
    [ "$(cut -d ' ' -f 2 $O/print/orders_$size)" = "$(cut -d ' ' -f 2 $O/print/orders_${size}_quick)" ] || { echo "orders_$size: the quick form differs" >&2; exit 1; }
    rm $O/print/orders_${size}_quick
done
cat $O/print/* >$O/checksums.txt || exit 1
diff workloads/checksums.txt $O/checksums.txt || bad=1
diff workloads/maps_hash.txt $O/maps_hash.txt || bad=1
diff workloads/floats.txt $O/floats.txt || bad=1
diff workloads/maps_hash_quality.txt $O/maps_hash_quality.txt || bad=1
[ $bad = 0 ] || { echo 'the output differs' >&2; exit 1; }
echo 'all as expected'
