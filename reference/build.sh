#!/bin/sh
# Builds the reference programs into out/reference/ and compares their
# checksums with workloads/checksums.txt.
# With -s they stop at undefined behavior (slower).
cd "$(dirname "$0")/.." || exit 1
mkdir -p out/reference || exit 1
F="-std=c17 -O2 -ffp-contract=off -Wall -Wextra -Werror"
[ "${1:-}" = -s ] && F="$F -fsanitize=undefined,address -fno-sanitize-recover=all"
one() { # name, source, more arguments
    n=$1; s=$2; shift 2
    # shellcheck disable=SC2086 # F holds several options.
    ${CC:-cc} $F "$@" "reference/$s.c" -o "out/reference/$n" && c=$("out/reference/$n") && echo "$n $c"
}
{
    one spawn spawn &
    one particles_columns particles_columns &
    one maps maps &
    one particles_lanes particles_lanes &
    one sprites sprites shared/sprites_draw.c &
    one orders_64 orders -DCAPACITY=64 shared/orders_messages.c &
    one orders_4096 orders -DCAPACITY=4096 shared/orders_messages.c &
    wait
} | LC_ALL=C sort >out/reference/checksums.txt
if ! diff workloads/checksums.txt out/reference/checksums.txt; then
    echo 'the checksums differ' >&2
    exit 1
fi
echo 'all checksums as expected'
