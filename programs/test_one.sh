#!/bin/sh
# Tests one program; programs/test.sh calls it and says what is tested.
cd "$(dirname "$0")/.." || exit 1
[ $# = 2 ] || { echo "use programs/test.sh" >&2; exit 2; }
O=out/programs/$1
T=$O/test
n=$2
# The largest bias with which nothing overflows, and the next one.
read -r LARGEST OVER <"$T/limits" || exit 1

bad=0
fail() { echo "$n: $1" >&2; bad=1; }
output() { # file, seconds that the run took, checksum
    awk -v seconds="$2" -v want="$3" '
        NR <= 1050 { if ($0 !~ /^[0-9]+$/) wrong = 1; sum += $0 }
        # As text: awk would compare numbers as f64 and miss the last digits.
        NR == 1051 { if (("x" $0) != ("x" want)) wrong = 1 }
        END { exit !(NR == 1051 && !wrong && sum > 0 && sum <= (seconds + 1) * 1e9) }' "$1"
}

start=$(date +%s)
"$O/$n" >"$T/$n.out" || fail "status $?"
output "$T/$n.out" $(($(date +%s) - start)) "$(cat "$T/want")" || fail "wrong times or another checksum"

got=$("$O/$n.check" 2>&1) || fail "$got"
case $got in "same: 1050 frames of "*) ;; *) fail "no comparison" ;; esac

for b in 5 $LARGEST; do
    start=$(date +%s)
    BENCH_BIAS=$b "$O/$n.bias" >"$T/$n.out" || fail "status $? with bias $b"
    output "$T/$n.out" $(($(date +%s) - start)) "$(cat "$T/want_$b")" || fail "wrong times or another checksum with bias $b"
done

case $n in
*-practical) ;;
*)
    # The inner shell takes the message about the signal.
    # shellcheck disable=SC2016 # $1 belongs to the inner shell.
    if BENCH_BIAS=$OVER sh -c '"$1"; exit $?' - "$O/$n.bias" >"$T/$n.out" 2>"$T/$n.stop"; then
        fail "no stop at an overflow"
    fi
    grep -Eq "integer overflow|attempt to (add|multiply) with overflow" "$T/$n.stop" || fail "it does not name an overflow of integers: $(head -3 "$T/$n.stop")"
    [ ! -s "$T/$n.out" ] || fail "output after an overflow"
    ;;
esac

# The steps of pool_steps.c, and then one object too many for the pool.
if [ -f "programs/$1/pool_test.c" ]; then
    got=$("$O/$n.pool" 2>&1) || fail "pool: $got"
    case $got in "same: "*" steps") ;; *) fail "the steps of the pool were not done" ;; esac
    # shellcheck disable=SC2016 # $1 belongs to the inner shell.
    if POOL_FULL=1 sh -c '"$1"; exit $?' - "$O/$n.pool" >"$T/$n.out" 2>"$T/$n.stop"; then
        fail "a full pool did not refuse"
    fi
    [ "$(cat "$T/$n.out")" = full ] || fail "the pool stopped before it was full, or went on"
    grep -Eqi 'pool is full|PoolFull|R0506' "$T/$n.stop" || fail "it does not say that the pool is full: $(head -3 "$T/$n.stop")"
fi

# Counts the lines of machine code and shows the first joined operation.
objdump -d "$O/$n" >"$T/$n.asm" || fail "objdump failed"
awk '
    /[ \t](vfn?m(add|sub)|fn?m(add|sub|la|ls)[ \t.])/ { if (!joined++) print "joined operation: " $0 }
    END { if (NR <= 100) print "no machine code read" }' "$T/$n.asm" >"$T/$n.code" || fail "the machine code was not searched"
: >"$T/$n.asm" # it is large
[ ! -s "$T/$n.code" ] || fail "$(cat "$T/$n.code")"
exit $bad
