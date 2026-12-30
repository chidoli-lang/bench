#!/bin/sh
# Tests the programs of a workload after programs/build.sh. It measures nothing.
#   1. The output is 1,050 times and the expected checksum. The times are not negative,
#      not all 0, and together at most about a second longer than the run by the clock
#      of the system. That is rough, so the file that takes the times, run_measure.c, is
#      also tested alone with known times, each of which must come out exactly.
#   2. After every frame the state is that of the reference program, all bits of it;
#      rounding is to nearest, and very small numbers are kept. In a second run the
#      program is asked for its results only after the last frame, as when it is measured.
#   3. With another bias the checksum is that of the reference program with it, so the
#      result depends on a number that no compiler knows.
#   4. With the largest bias that the page allows, one operation just fits into an i64.
#      With a bias that is larger by 1 it overflows, and a program of the class "same
#      checks" must then stop and say so.
#   5. The executable has no instruction that joins a multiplication and an addition.
#      The whole file is read, so also code that no frame reaches; libraries that are
#      linked dynamically are not.
#   6. The pool of a program finds, removes and goes through exactly the objects that are
#      there, in about 3.5 million steps that are the same for all languages. No handle finds a
#      removed object, also after its place was given away, and a full pool stops.
#   7. The map of a program finds, replaces, removes, adds and changes exactly what is
#      there, in about 4 million steps that are the same for all languages, and then in
#      those of the 1,050 frames, each lookup too. With one key more than the room asked
#      for it stops, or takes it and grows with 99,999 others. In maps_same_hash it gets the hash values of the page, and in maps the
#      function inside Chidoli's map gives them.
#   8. A program of sprites draws once in each frame, in the measured time. In step 2 every
#      field of every rectangle of the list, in order, and all pixels are compared too.
#   9. The book of a program of orders gives the answers and the states of the reference
#      program for the seven lists of messages of workloads/orders.md, and a wrong message
#      changes nothing in it, see book_steps.c. No bias makes one of its numbers too large,
#      so for step 4 it gets a message beyond the limits of the page.
# JOBS programs are tested at once, by default as many as there are processors.
cd "$(dirname "$0")/.." || exit 1
W=${1:-particles_columns}
O=out/programs/$W
T=$O/test
mkdir -p "$T" || exit 1
R=${W%_same_hash} # both tables of maps have one reference program
case $W in orders_*) R=orders CAPACITY=${W#orders_} ;; *) CAPACITY="" ;; esac
sed -n "s/^${W%_same_hash} //p" workloads/checksums.txt >"$T/want"
[ -s "$T/want" ] || { echo "no checksum for $W" >&2; exit 2; }
case $W in sprites) shared=shared/sprites_draw.c ;; orders_*) shared=shared/orders_messages.c ;; *) shared="" ;; esac
${CC:-cc} -std=c17 -O2 -ffp-contract=off ${CAPACITY:+-DCAPACITY=$CAPACITY} "reference/$R.c" ${shared:+"$shared"} programs/common/test_bias.c -o "$T/reference" || exit 1
${CC:-cc} -std=c17 -O2 -Wall -Wextra programs/common/measure_test.c -o "$T/measure_test" || exit 1
"$T/measure_test" >"$T/times" || { echo "measure_test: status $?" >&2; exit 1; }
{ awk 'BEGIN { for (i = 0; i < 1050; i++) print 1000000025 + i }' && echo 12638149817160282822; } | cmp - "$T/times" || exit 1
for i in 1 2 3 4 5 6 7 8 9 10; do
    # shellcheck disable=SC2016 # the inner shell takes the message about the signal.
    sh -c '"$1" "$2"; exit $?' - "$T/measure_test" $i >/dev/null 2>&1
    [ $? = 134 ] || { echo "run_measure.c allows wrong call $i" >&2; exit 1; } # 134: abort
done
case $W in
particles_columns) echo 9223372036853775808 9223372036853775809 ;; # 999,999 + bias, the last i
spawn) echo 7370519323 7370519324 ;; # the first step of rng: (987654321 + bias) * 1103515245 + 12345
particles_lanes) echo 8111360065 8111360066 ;; # the first step of rng: (246813579 + bias) * 1103515245 + 12345
sprites) echo 1831433053 1831433054 ;; # u32(2463534242 + bias)
orders_*) echo 8165336179 - ;; # the first step of rng where the messages are made, not in the program
maps*) echo 4294767299 4294767300 ;; # u32(i + bias) of the last key that is not there
*) echo "no largest bias for $W" >&2; exit 2 ;;
esac >"$T/limits"
# Other values of bias. In particles_lanes 1 lets one of the last three particles, which are
# done one by one, touch the first post; with 0 and 5 none of them does.
case $W in particles_lanes) echo 1 5 ;; *) echo 5 ;; esac >"$T/biases" && read -r biases <"$T/biases" || exit 1
for b in $biases "$(cut -d ' ' -f 1 "$T/limits")"; do
    BENCH_BIAS=$b "$T/reference" >"$T/want_$b" || { echo "the reference program refuses bias $b" >&2; exit 1; }
    if cmp -s "$T/want" "$T/want_$b"; then echo "bias $b changes nothing" >&2; exit 1; fi
done
# Every compiler and class of the languages asked for must be there, each once.
[ "$(uname -s)" = Linux ] && c="clang gcc" || c=clang
for p in ${PROGRAMS:-c cpp rust zig odin chidoli}; do
    case $W/$p in maps/c | maps_same_hash/chidoli) continue ;; esac # no such program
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
if [ "$W" = maps ] && grep -q '^chidoli' "$T/names"; then
    # The map with i32 keys must use this function, and it must be the one of the page.
    grep -q '^CHD_DEFINE_MAP([a-z0-9_]*, int32_t, int64_t, chd_map_short_home,' "$O/parts/chidoli_main.c" || { echo "Chidoli's map has another hash function" >&2; exit 1; }
    cut -d ' ' -f 1,2 workloads/maps_hash.txt >"$T/hash"
    [ "$(wc -l <"$T/hash" | tr -d ' ')" = 10 ] || { echo "no 10 hash values to compare" >&2; exit 1; }
    cut -d ' ' -f 1 "$T/hash" >"$T/hash_keys"
    programs/limited.sh "$O/chidoli_hash" <"$T/hash_keys" >"$T/hash_chidoli" || { echo "chidoli_hash: status $?" >&2; exit 1; }
    diff "$T/hash" "$T/hash_chidoli" || { echo "Chidoli's hash values differ from the page" >&2; exit 1; }
fi
if [ "$CAPACITY" ]; then
    # The seven lists, and for each the numbers of all and of the wrong messages.
    rm -rf "${T:?}/lists" && mkdir "$T/lists" &&
        ${CC:-cc} -std=c17 -O2 reference/orders_cases.c -o "$T/orders_cases" && cp "$T/reference" "$T/$W" &&
        OUT=$T reference/orders_lists.sh "$CAPACITY" "$T/lists" || exit 1
    sed -n "s/^$CAPACITY //p" workloads/orders_lists.txt | cut -d ' ' -f 1-4 >"$T/lists.txt"
    [ "$(wc -l <"$T/lists.txt" | tr -d ' ')" = 7 ] || { echo "no seven lists" >&2; exit 1; }
    while read -r list _ _ sum; do
        [ "$(cksum <"$T/lists/${CAPACITY}_$list" | cut -d ' ' -f 1)" = "$sum" ] || { echo "another list $list" >&2; exit 1; }
    done <"$T/lists.txt" || exit 1
    # Each program with each list is a task of its own, the longest lists first.
    sort -k 2,2nr "$T/lists.txt" | while read -r list all wrong _; do sed "s/\$/ $list $all $wrong/" "$T/names"; done >"$T/tasks" || exit 1
    # The messages of the 1,050 frames.
    all=$("$T/reference" messages 0 1050 2>/dev/null | head -1050000 | "$T/reference" verify -) || exit 1
    sed "s/\$/ frames $all/" "$T/names" >"$T/frames" && cat "$T/tasks" >>"$T/frames" && mv "$T/frames" "$T/tasks" || exit 1
    [ "$(wc -l <"$T/tasks" | tr -d ' ')" = $((8 * count)) ] || { echo "tasks are missing" >&2; exit 1; }
    cat "$T/names" >>"$T/tasks" || exit 1
else
    cp "$T/names" "$T/tasks" || exit 1
fi
xargs -P "${JOBS:-$(getconf _NPROCESSORS_ONLN)}" -L 1 programs/test_one.sh "$W" <"$T/tasks" || exit 1
echo "all $count programs as expected"
