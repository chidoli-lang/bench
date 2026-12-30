#!/bin/sh
# Tests the reference programs beyond their checksums, after reference/build.sh:
# the lists of messages for `orders`, and the recording of rectangles.
# SIZES="64" leaves out the large book, which takes most of the time.
cd "$(dirname "$0")/.." || exit 1
O=out/reference
L=out/lists
rm -rf $L && mkdir -p $L || exit 1
export LC_ALL=C

# The complete states are compared inside the reference program (verify). What it
# writes for others is tested here: the lines of `replay`, and for the small book
# and the shorter lists of the large one also the complete `states`.
#
# After each message the reference program copies everything back that a wrong
# message changed. Here this is looked at from outside: the reason is the expected
# one where the list has one (all wrong messages but those of the seeds), a wrong message changes nothing, and without the wrong messages all others
# have the same answers and leave the same states.
list() { # size, name
    p=$O/orders_$1 f=$L/$1_$2
    "$p" replay "$f" >"$f.replay" & first=$!
    "$p" right "$f" >"$f.right" && "$p" replay "$f.right" >"$f.right_replay" || return 1
    wait $first || return 1
    "$p" verify "$f" >"$f.verify" || { echo "$f: $(cat "$f.verify")" >&2; return 1; }
    case $1_$2 in 4096_cases*) ;; *)
        { "$p" states "$f" 1 9999999; echo $? >"$f.status"; } | "$O/orders_states" "$1" "$f.replay" >"$f.states" &&
            [ "$(cat "$f.status")" = 0 ] && [ "$(cat "$f.states")" = "$(cut -d' ' -f1 "$f.verify")" ] || { echo "$f: states: $(cat "$f.states")" >&2; return 1; }
    esac
    awk '
        FILENAME == ARGV[1] { if ($1 != "#") n++; else if ($2 == "wrong") want[n + 1] = $3 + 0; next }
        FILENAME == ARGV[2] {
            count++
            state = $3 " " $4 " " $5 " " $6 " " $7 " " $8
            if ($1 in want && want[$1] != $2) { print "message " $1 ": the reason is " $2 ", not " want[$1]; bad = 1 }
            if ($1 in want == 0 && $2 < 8 && FILENAME !~ /_seed_/) { print "message " $1 ": wrong without an expected reason"; bad = 1 }
            if ($2 < 8) { wrong++; if (count > 1 && state != last) { print "message " $1 " is wrong and changed the book"; bad = 1 } }
            else right[++rights] = $2 " " state
            last = state
            next
        }
        { m++; $1 = ""; if (" " right[m] != $0) { print "without wrong messages, message " m " differs"; bad = 1; exit } }
        END {
            if (m != rights || n != count) { print "messages are missing"; bad = 1 }
            if (!bad) print count, wrong
            exit bad
        }' "$f" "$f.replay" "$f.right_replay" >"$f.result" || { echo "$f: $(cat "$f.result")" >&2; return 1; }
    [ "$(cat "$f.result")" = "$(cat "$f.verify")" ] || { echo "$f: verify counts otherwise" >&2; return 1; }
    echo "$1 $2 $(cat "$f.result") $(cksum <"$f" | cut -d' ' -f1) $(cksum <"$f.replay" | cut -d' ' -f1)" >"$f.line"
    rm -f "$f.right_replay" "$f.right"
}

pids=
for size in ${SIZES:-64 4096}; do
    # One order is left at the end; the book becomes full, loses a quarter, and becomes
    # full again. Nothing can be filled any more, since cash is at its limit.
    { cat reference/lists/orders_limits.txt && awk -v n="$size" 'BEGIN {
        for (i = 1; i < n; i++) print "ADD " 1000 + i " 1 1"
        for (i = 1; i <= n / 4; i++) print "CANCEL " 1000 + 3 * i
        for (i = 1; i <= n / 4; i++) print "ADD " 900000 - i " 1 1"
    }'; } >"$L/${size}_limits" || exit 1
    for parts in 2_4 5_6 7_7 8_8; do
        $O/orders_cases "$size" ${parts%_*} ${parts#*_} >"$L/${size}_cases_$parts" || exit 1
    done
    for seed in 1 2; do "$O/orders_$size" messages $seed 50 >"$L/${size}_seed_$seed" || exit 1; done
    for name in limits cases_2_4 cases_5_6 cases_7_7 cases_8_8 seed_1 seed_2; do list "$size" $name & pids="$pids $!"; done
done
reference/compare_rects.sh $O/sprites_record & pids="$pids $!"
bad=0
for p in $pids; do wait "$p" || bad=1; done
[ $bad = 0 ] || exit 1
for size in ${SIZES:-64 4096}; do
    grep "^$size " workloads/orders_lists.txt >$L/want
    cat "$L/$size"_*.line | sort >$L/got
    diff $L/want $L/got || bad=1
done
[ $bad = 0 ] || { echo 'the lists of messages or their results differ' >&2; exit 1; }
echo 'all lists as expected'
