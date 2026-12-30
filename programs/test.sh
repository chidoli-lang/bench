#!/bin/sh
# Tests the programs of a workload after programs/build.sh. It measures nothing.
#   1. The checksum is the expected one.
#   2. After every frame the state is that of the reference program, all bits of it;
#      rounding is to nearest, and very small numbers are kept.
#   3. With bias 5 the checksum is that of the reference program with bias 5, so the
#      result depends on a number that no compiler knows.
#   4. With the largest i64 as bias, i + bias overflows: the program must stop, if it
#      belongs to the class "same checks".
#   5. The executable has no instruction that joins a multiplication and an addition.
cd "$(dirname "$0")/.." || exit 1
W=${1:-particles_columns}
O=out/programs/$W
T=$O/test
rm -rf "$T" && mkdir -p "$T" || exit 1
want=$(sed -n "s/^$W //p" workloads/checksums.txt)
[ -n "$want" ] || { echo "no checksum for $W" >&2; exit 2; }
${CC:-cc} -std=c17 -O2 -ffp-contract=off "reference/$W.c" programs/common/test_bias.c -o "$T/reference" &&
    want_5=$(BENCH_BIAS=5 "$T/reference") || exit 1
[ "$want_5" != "$want" ] || { echo "bias changes nothing" >&2; exit 1; }

fail() { echo "$n: $1" >&2; bad=1; }
one() {
    n=$1 bad=0
    got=$("$O/$n") && [ "$(echo "$got" | wc -l)" -eq 1051 ] && [ "$(echo "$got" | tail -1)" = "$want" ] || fail "another checksum"
    got=$("$O/$n.check" 2>&1) || fail "$got"
    case $got in "same: 1050 frames of "*) ;; *) fail "no comparison: $got" ;; esac
    got=$(BENCH_BIAS=5 "$O/$n.bias") && [ "$(echo "$got" | tail -1)" = "$want_5" ] || fail "another checksum with bias 5"
    case $n in *-practical) ;; *)
        # The inner shell takes the message about the signal.
        if BENCH_BIAS=9223372036854775807 sh -c '"$1"; exit $?' - "$O/$n.bias" >"$T/$n.stop" 2>&1; then
            fail "no stop at an overflow"
        fi
        ;;
    esac
    objdump -d "$O/$n" >"$T/$n.asm" && [ "$(wc -l <"$T/$n.asm")" -gt 100 ] || fail "no machine code read"
    if grep -E '[[:space:]](vfn?m(add|sub)|fn?m(add|sub|la|ls)[[:space:].])' "$T/$n.asm" >"$T/$n.joined"; then
        fail "joined operations: $(head -1 "$T/$n.joined")"
    fi
    rm -f "$T/$n.asm"
    return $bad
}
sed 's/:.*//' "$O/commands.txt" >"$T/names" || exit 1
pids="" count=0
while read -r f; do
    one "$f" </dev/null & pids="$pids $!"
    count=$((count + 1))
done <"$T/names"
bad=0
for p in $pids; do wait "$p" || bad=1; done
[ $count -gt 0 ] && [ $bad = 0 ] || exit 1
echo "all $count programs as expected"
