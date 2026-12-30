#!/bin/sh
# Tests the programs of a workload after programs/build.sh. It measures nothing.
#   1. The output is 1,050 times, which are not negative, not all 0 and together not
#      longer than the run, and the expected checksum.
#   2. After every frame the state is that of the reference program, all bits of it;
#      rounding is to nearest, and very small numbers are kept.
#   3. With another bias the checksum is that of the reference program with it, so the
#      result depends on a number that no compiler knows.
#   4. i + bias may reach the largest i64. With a bias that is larger by 1, only the
#      last i overflows; a program of the class "same checks" must then stop and say so.
#   5. The executable has no instruction that joins a multiplication and an addition.
#      The whole file is read, so also code that no frame reaches; libraries that are
#      linked dynamically are not.
# JOBS programs are tested at once, by default as many as there are processors.
cd "$(dirname "$0")/.." || exit 1
W=${1:-particles_columns}
O=out/programs/$W
T=$O/test
mkdir -p "$T" || exit 1
sed -n "s/^$W //p" workloads/checksums.txt >"$T/want"
[ -s "$T/want" ] || { echo "no checksum for $W" >&2; exit 2; }
${CC:-cc} -std=c17 -O2 -ffp-contract=off "reference/$W.c" programs/common/test_bias.c -o "$T/reference" || exit 1
for b in 5 9223372036853775808; do
    BENCH_BIAS=$b "$T/reference" >"$T/want_$b" || exit 1
    if cmp -s "$T/want" "$T/want_$b"; then echo "bias $b changes nothing" >&2; exit 1; fi
done
# Without PROGRAMS every language, class and compiler must be there.
count=$(wc -l <"$O/names.txt" | tr -d ' ')
[ "$(uname -s)" = Linux ] && all=16 || all=11
[ -n "${PROGRAMS:-}" ] || [ "$count" = "$all" ] || { echo "$count programs, and must be $all" >&2; exit 1; }
[ "$count" -gt 0 ] || exit 1
xargs -P "${JOBS:-$(getconf _NPROCESSORS_ONLN)}" -n 1 programs/test_one.sh "$W" <"$O/names.txt" || exit 1
echo "all $count programs as expected"
