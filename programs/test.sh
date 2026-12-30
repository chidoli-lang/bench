#!/bin/sh
# Tests the programs of a workload after programs/build.sh. It measures nothing.
#   1. The output is 1,050 times and the expected checksum. The times are not negative,
#      not all 0, and together at most about a second longer than the run by the clock
#      of the system. That is rough, so the file that takes the times, run_measure.c, is
#      also tested alone with known times, each of which must come out exactly.
#   2. After every frame the state is that of the reference program, all bits of it;
#      rounding is to nearest, and very small numbers are kept.
#   3. With another bias the checksum is that of the reference program with it, so the
#      result depends on a number that no compiler knows.
#   4. With the largest bias that the page allows, one operation just fits into an i64.
#      With a bias that is larger by 1 it overflows, and a program of the class "same
#      checks" must then stop and say so.
#   5. The executable has no instruction that joins a multiplication and an addition.
#      The whole file is read, so also code that no frame reaches; libraries that are
#      linked dynamically are not.
#   6. The pool of a program finds, removes and goes through exactly the objects that are
#      there, in 3 million steps that are the same for all languages. No handle finds a
#      removed object, also after its place was given away, and a full pool stops.
# JOBS programs are tested at once, by default as many as there are processors.
cd "$(dirname "$0")/.." || exit 1
W=${1:-particles_columns}
O=out/programs/$W
T=$O/test
mkdir -p "$T" || exit 1
sed -n "s/^$W //p" workloads/checksums.txt >"$T/want"
[ -s "$T/want" ] || { echo "no checksum for $W" >&2; exit 2; }
${CC:-cc} -std=c17 -O2 -ffp-contract=off "reference/$W.c" programs/common/test_bias.c -o "$T/reference" || exit 1
mkdir -p out/programs/measure_test && ${CC:-cc} -std=c17 -O2 -Wall -Wextra programs/common/measure_test.c -o "$T/measure_test" || exit 1
"$T/measure_test" >"$T/times" || { echo "measure_test: status $?" >&2; exit 1; }
{ awk 'BEGIN { for (i = 0; i < 1050; i++) print 1000000025 + i }' && echo 12638149817160282822; } | cmp - "$T/times" || exit 1
for i in 1 2 3 4 5 6 7 8 9 10; do
    # shellcheck disable=SC2016 # the inner shell takes the message about the signal.
    if sh -c '"$1" "$2"; exit $?' - "$T/measure_test" $i >/dev/null 2>&1; then echo "run_measure.c allows wrong call $i" >&2; exit 1; fi
done
case $W in
particles_columns) echo 9223372036853775808 9223372036853775809 ;; # 999,999 + bias, the last i
spawn) echo 7370519323 7370519324 ;; # the first step of rng: (987654321 + bias) * 1103515245 + 12345
*) echo "no largest bias for $W" >&2; exit 2 ;;
esac >"$T/limits"
for b in 5 "$(cut -d ' ' -f 1 "$T/limits")"; do
    BENCH_BIAS=$b "$T/reference" >"$T/want_$b" || exit 1
    if cmp -s "$T/want" "$T/want_$b"; then echo "bias $b changes nothing" >&2; exit 1; fi
done
# Every compiler and class of the languages asked for must be there, each once.
[ "$(uname -s)" = Linux ] && c="clang gcc" || c=clang
for p in ${PROGRAMS:-c cpp rust zig odin chidoli}; do
    case $p in
    c | cpp) for b in $c; do echo "${p}_$b-checked" && echo "${p}_$b-practical"; done ;;
    chidoli) for b in $c; do echo "chidoli_$b-both"; done ;;
    *) echo "$p-checked" && echo "$p-practical" ;;
    esac
done | LC_ALL=C sort >"$T/names"
LC_ALL=C sort "$O/names.txt" >"$T/built" || exit 1
diff "$T/names" "$T/built" || { echo "other programs than expected" >&2; exit 1; }
[ -s "$T/names" ] || exit 1
count=$(wc -l <"$T/names" | tr -d ' ')
xargs -P "${JOBS:-$(getconf _NPROCESSORS_ONLN)}" -n 1 programs/test_one.sh "$W" <"$T/names" || exit 1
echo "all $count programs as expected"
