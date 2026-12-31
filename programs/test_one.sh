#!/bin/sh
# Tests one program; programs/test.sh calls it and says what is tested. With a list of
# messages, or `frames` for those of the workload, the number of its messages and that of the
# wrong ones, it tests the book of the program with this list and nothing else.
cd "$(dirname "$0")/.." || exit 1
[ $# = 2 ] || [ $# = 5 ] || { echo "use programs/test.sh" >&2; exit 2; }
O=out/programs/$1
T=$O/test
n=$2
# The largest bias with which nothing overflows, and the next one.
read -r LARGEST OVER <"$T/limits" || exit 1
read -r biases <"$T/biases" || exit 1

bad=0
# Whether a program ended itself with an error: not well, not after too long a time or by a
# kill, and it was there.
refused() { case $1 in 0 | 124 | 126 | 127 | 137 | 143) return 1 ;; esac; }
fail() {
    echo "$n: $1" >&2
    bad=1
    # programs/faults.sh waits for one message. After it the rest would take time for nothing.
    [ -z "$FAULT" ] || ! printf '%s\n' "$n: $1" | grep -Eq "^$n: $FAULT" || exit 1
}
# run_check.c says what differs and ends with 1; any other status is no comparison.
different() {
    if [ "$1" = 1 ]; then fail "$got"; else fail "status $* of the comparison: $(one_line "$got")"; fi
}
one_line() { printf %s "$1" | tr '\n' ' '; }
# Three questions about an output, so that a missing one is not taken for a wrong result.
output() { # file, seconds that the run took, checksum, what to add to a message
    [ "$(awk '(NR <= 1050 && /^[0-9]+ [0-9]+$/) || (NR == 1051 && /^[0-9]+$/) { n++ } END { print NR, n }' "$1")" = "1051 1051" ] || { fail "the output is not 1,050 times and a checksum$4"; return; }
    right_times "$1" "$2" || fail "wrong times$4"
    [ "$(tail -1 "$1")" = "$3" ] || fail "another checksum: $(tail -1 "$1") and must be $3$4"
}
right_times() {
    # No frame begins before the one before it has ended. Awk computes exactly only up to 2^53, so
    # the times are taken from the second in which the first frame began.
    awk -v seconds="$2" '
        function since(t,    n) { n = length(t) - 9; return n <= 0 ? t - base * 1e9 : (substr(t, 1, n) - base) * 1e9 + substr(t, n + 1) }
        NR == 1 { base = length($1) > 9 ? substr($1, 1, length($1) - 9) : 0; first = since($1) }
        NR <= 1050 { sum += $2; begun = since($1); if (NR > 1 && begun < end) bad = 1; end = begun + $2 }
        END { exit !(!bad && sum > 0 && end - first <= (seconds + 1) * 1e9) }' "$1"
}

if [ $# = 5 ]; then
    case $3 in frames) modes=frames ;; *) modes="list each" ;; esac
    for mode in $modes; do
        got=$(BOOK_TEST=${mode#list} BOOK_LIST=$T/lists/${1#orders_}_$3 programs/limited.sh "$O/$n.book" 2>&1) || fail "$3 ($mode): status $?: $(one_line "$got")"
        [ "$mode" = each ] && series=$5 || series=0
        case $got in "same: $4 messages, $5 wrong, $series series after a wrong one, "[1-9]*" more, "[1-9]*) ;; *) fail "$3 ($mode): the messages were not compared" ;; esac
    done
    exit $bad
fi

# Rule 8 of METHOD.md: no times are kept, however this ends.
trap ': >"$T/$n.out"; : >"$T/$n.draws"' EXIT
trap 'exit 1' HUP INT TERM
start=$(date +%s)
# The output of a program that then ended with an error says nothing.
if programs/limited.sh "$O/$n" >"$T/$n.out"; then
    output "$T/$n.out" $(($(date +%s) - start)) "$(cat "$T/want")" ""
else
    fail "status $?"
fi
: >"$T/$n.out"

got=$(programs/limited.sh "$O/$n.check" 2>&1) || different $? after each frame
case $got in "same: 1050 frames, "*" values after each") ;; *) fail "no comparison" ;; esac
got=$(BENCH_STOP=last programs/limited.sh "$O/$n.check" 2>&1) || different $? at the end
case $got in "same: 1050 frames, "*" values at the end") ;; *) fail "no comparison at the end" ;; esac

for b in $biases $LARGEST; do
    start=$(date +%s)
    if BENCH_BIAS=$b programs/limited.sh "$O/$n.bias" >"$T/$n.out"; then
        output "$T/$n.out" $(($(date +%s) - start)) "$(cat "$T/want_$b")" " with bias $b"
    else
        fail "status $? with bias $b"
    fi
    : >"$T/$n.out"
done

if [ "$1" = sprites ]; then
    # The run that measures the share of the drawing function does the same work, and its times can be right.
    start=$(date +%s)
    if programs/limited.sh "$O/$n.draw" >"$T/$n.out" 2>"$T/$n.draws"; then
        output "$T/$n.out" $(($(date +%s) - start)) "$(cat "$T/want")" " with the time of the drawing function"
    else
        fail "status $? with the time of the drawing function"
    fi
    got=$(awk -v quiet=1 -f measure/drawing.awk "$T/$n.out" "$T/$n.draws") || fail "$got"
    : >"$T/$n.out"
    : >"$T/$n.draws"
fi

case $n in
*-practical) ;;
*)
    if [ "$OVER" = - ]; then
        BOOK_TEST=over programs/limited.sh "$O/$n.book" >"$T/$n.out" 2>"$T/$n.stop"
        over_status=$?
        grep -q '^given$' "$T/$n.stop" || fail "the message with an overflow was not given: $(one_line "$(cat "$T/$n.out")")"
        ! grep -q '^answered$' "$T/$n.stop" || fail "the message with an overflow was answered: status $over_status"
        (exit $over_status)
    else
        BENCH_BIAS=$OVER programs/limited.sh "$O/$n.bias" >"$T/$n.out" 2>"$T/$n.stop"
    fi
    status=$?
    refused $status || fail "no stop at an overflow: status $status"
    names='integer overflow|attempt to (add|multiply) with overflow|R0104|integer does not fit in destination type'
    if [ "$OVER" = - ]; then
        # It must be the multiplication of the answer. Rust and Chidoli say its line; the hand
        # written checks say that it is a multiplication, the only one for an ADD. Zig says
        # neither, but the message before, whose amount is smaller by 1, was answered.
        line() { grep -n "$2" "programs/orders/$1" | cut -d : -f 1; }
        case $n in
        c_* | cpp_*) names='^integer overflow in a multiplication$' ;;
        odin-*) names='panic: integer overflow in a multiplication$' ;;
        rust-*)
            names='^attempt to multiply with overflow$'
            grep -q "panicked at programs/orders/book.rs:$(line book.rs '^ *amount \* 8$'):" "$T/$n.stop" || fail "another line overflowed"
            ;;
        zig-*) names='^thread [0-9]+ panic: integer overflow$' ;;
        chidoli_*) names="^stop\\[R0101\\] programs/orders/book.chi:$(line book.chi '^ *return amount \* 8$'):[0-9]+: integer overflow\$" ;;
        esac
    fi
    grep -Eq "$names" "$T/$n.stop" || fail "it does not name an overflow of integers: $(head -3 "$T/$n.stop")"
    [ ! -s "$T/$n.out" ] || fail "output after an overflow"
    ;;
esac

# The steps of pool_steps.c, and then one object too many for the pool.
if [ "$1" = spawn ]; then
    got=$(programs/limited.sh "$O/$n.pool" 2>&1) || fail "pool: status $?: $(one_line "$got")"
    case $got in "same: "*" steps") ;; *) fail "the steps of the pool were not done" ;; esac
    POOL_FULL=1 programs/limited.sh "$O/$n.pool" >"$T/$n.out" 2>"$T/$n.stop"
    status=$?
    refused $status || fail "a full pool did not refuse: status $status"
    [ "$(cat "$T/$n.out")" = full ] || fail "the pool stopped before it was full, or went on"
    grep -Eqi 'pool is full|PoolFull|R0506' "$T/$n.stop" || fail "it does not say that the pool is full: $(head -3 "$T/$n.stop")"
fi

# The steps of map_steps.c.
case $1 in maps*) map=yes ;; *) map=no ;; esac
if [ $map = yes ]; then
    got=$(programs/limited.sh "$O/$n.map" 2>&1) || fail "map: status $?: $(one_line "$got")"
    case $got in "same: 4066811 steps") ;; *) fail "the steps of the map were not done: $got" ;; esac
    got=$(MAP_TEST=run programs/limited.sh "$O/$n.map" 2>&1) || { fail "map in the frames: status $?: $(one_line "$got")"; got=; }
    # How large the map is, as its library says it. reference/maps_hash_quality.c counts with
    # these numbers of places. Rust says how many
    # keys fit without growing, 7/8 of the places; that number falls while removed keys
    # leave traces.
    case $n in
    c_* | odin-*) room=262144 same=yes ;; # the usual map of Odin has half as many at first
    cpp_*) [ "$(uname -s)" = Linux ] && room=107897 || room=100003; same=yes ;;
    rust-*) room=114688 same=no ;;
    zig-*) room=131072 same=yes ;;
    chidoli_*) room='' same=no ;; # Chidoli does not say it
    esac
    first=$room
    case $1/$n in maps/odin-*) first=131072 ;; esac
    want="same: 136703153 steps${room:+, room $first before the first key, then 1051 times from }"
    [ "$same" = no ] || want="$want$room to $room"
    case $n in zig-*) want="$want, 1051 times 31072 places free" ;; esac
    case $got in "$want"*) ;; *) fail "the frames were not done with the map, or it has another size: $got" ;; esac
    [ "$same$room" != no114688 ] || case $got in *" to 114688") ;; *) fail "the map grew: $got" ;; esac
    MAP_TEST=full programs/limited.sh "$O/$n.map" >"$T/$n.out" 2>"$T/$n.stop"
    status=$?
    case $1/$n in
    maps/chidoli* | maps_same_hash/c_* | maps_same_hash/odin-*) # room for a fixed number
        refused $status && [ "$(cat "$T/$n.out")" = full ] || fail "the map stopped before it was full, or went on: status $status: $(one_line "$(cat "$T/$n.out" "$T/$n.stop")")"
        grep -Eq 'map is full' "$T/$n.stop" || fail "it does not say that the map is full: $(head -3 "$T/$n.stop")"
        ;;
    *)
        [ $status = 0 ] || fail "the map did not grow: status $status"
        # It took one key more and then all others, and is larger than before.
        awk 'NR == 1 { ok = $0 == "full" } NR == 2 { ok = ok && $0 == "one more" } NR == 3 { ok = ok && /^same: 600018 steps, room / && $14 > $5 } END { exit !(ok && NR == 3) }' "$T/$n.out" ||
            fail "the map did not grow: $(tail -1 "$T/$n.out")"
        ;;
    esac
fi
if [ "$1" = maps_same_hash ]; then
    case $n in c_* | odin-*) form=h ;; *) form=r ;; esac
    got=$(MAP_TEST=hash MAP_FORM=$form programs/limited.sh "$O/$n.map" 2>&1) || fail "hash function: status $?: $got"
    case $got in "same: 200018 steps") ;; *) fail "the hash values were not compared" ;; esac
fi

# Counts the lines of machine code and shows the first joined operation.
objdump -d "$O/$n" >"$T/$n.asm" || fail "objdump failed"
awk '
    /[ \t](vfn?m(add|sub)|fn?m(add|sub|la|ls)[ \t.])/ { if (!joined++) print "joined operation: " $0 }
    END { if (NR <= 100) print "no machine code read" }' "$T/$n.asm" >"$T/$n.code" || fail "the machine code was not searched"
: >"$T/$n.asm" # it is large
[ ! -s "$T/$n.code" ] || fail "$(cat "$T/$n.code")"
exit $bad
