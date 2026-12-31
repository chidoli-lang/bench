#!/bin/sh
# Tests the scripts for rules 5 and 6 with made data; no program is built or timed.
#   1. change.sh: the number stands once in the source of every program, as in the reference.
#   2. builds.awk: known figures, the limit of the control just kept and just broken, builds missing.
#   3. built.sh: executables with the right and with other checksums. sizes.sh: the control.
# measure/build.sh must have run. The data stay in out/measure/builds.
# fail ends this script, so A && B || fail is what it looks like.
# shellcheck disable=SC2015
cd "$(dirname "$0")/.." || exit 1
T=out/measure/builds/$$
mkdir -p $T || exit 1
fail() { echo "$1" >&2; exit 1; }

while read -r w n; do
    file=$(measure/source.sh "$w" "$n") && measure/change.sh "$w" "$file" 1 >$T/first && measure/change.sh "$w" "$file" 11 >$T/last || fail "not changed: $w $n"
    for f in first last; do
        [ "$(diff "$file" $T/$f | grep -c '^>')" = 1 ] || fail "$w $n: not one line is changed"
    done
    if cmp -s $T/first $T/last; then fail "$w $n: the same change twice"; fi
done <measure/programs.txt
for text in 'x = 17; y = 17;' 'x = 0x17 + a17 + 17.5 + 117 + 1717;' ''; do
    echo "$text" >$T/wrong
    if measure/change.sh spawn $T/wrong 1 >/dev/null 2>&1; then fail "change.sh takes '$text'"; fi
done
echo '1717 0x17 (17) 17.5 _17' >$T/right
[ "$(measure/change.sh spawn $T/right 2)" = '1717 0x17 (19) 17.5 _17' ] || fail "change.sh changes something else"
if measure/change.sh spawn $T/right 12 >/dev/null 2>&1; then fail "change.sh has a twelfth value"; fi

# Round 1 takes much longer. In the others the times are not in order.
made() { # the slowest build of the control
    awk -v slowest="$1" 'BEGIN {
        for (r = 1; r <= 11; r++) {
            t = r == 1 ? 9000000000 : 3000000000 + (r * 7) % 11 * 1000
            print r, "control control first", (r == 1 ? 1 : r == 6 ? slowest : 1000000000 + r)
            print r, "w c_gcc-practical empty", t
            print r, "w c_gcc-practical first", t + 1
            print r, "w c_gcc-practical changed", t + 2
        } }' >$T/builds.txt
}
verdict() { awk -v D=$T -f measure/builds.awk measure/limits.txt "${1:-$T/builds.txt}"; }
made 1100000002
[ "$(verdict)" = steady ] || fail "a control within the limit: $(verdict)"
# (r * 7) % 11 for r from 2 to 11 is 3 10 6 2 9 5 1 8 4 0.
grep -Fqx "w c_gcc-practical first | 3000004501.0 3000000001 3000010001" $T/figures.txt || fail "other figures: $(cat $T/figures.txt)"
made 1100000003
[ "$(verdict)" = "unsteady: the control took from 1000000002 to 1100000003 ns" ] || fail "a control outside the limit: $(verdict)"
made 1000000000
for wrong in '/^7 .*first/d' '/^11 w/d' '/empty/d' '/control/d' 's/^3 w c_gcc-practical first/2 w c_gcc-practical first/' '5s/[0-9]*$/-1/' '5s/[0-9]*$/0/' '5s/$/ 1/' '/^11/d'; do
    sed "$wrong" $T/builds.txt >$T/wrong.txt
    if cmp -s $T/builds.txt $T/wrong.txt; then fail "nothing changed: $wrong"; fi
    if verdict $T/wrong.txt >/dev/null; then fail "builds.awk takes $wrong"; fi
done

measure/sizes.sh /dev/null $T/nothing || fail "sizes.sh with an empty list"
echo "w control out/measure/control 1" >$T/list
size=$(measure/sizes.sh $T/list $T/stripped) || fail "sizes.sh ends with an error"
case $size in "w control $(wc -c <$T/stripped/w.control | tr -d ' ') libc.so.6" | "w control $(wc -c <$T/stripped/w.control | tr -d ' ') libSystem.B.dylib") ;; *) [ "$(uname -s)" = Linux ] && case $size in *" ld-linux-x86-64.so.2 libc.so.6") ;; *) fail "sizes.sh: $size" ;; esac ;; esac
[ "$(wc -c <$T/stripped/w.control)" -lt "$(wc -c <out/measure/control)" ] || fail "sizes.sh does not strip"

if [ "$(uname -s)" != Linux ]; then
    echo "the scripts for builds as expected, without the executables"
    exit
fi
attempt() { # directory, checksum for the changed one of round 2
    mkdir -p "$1/r1" "$1/r2" || return 1
    normal=$(sed -n 's/^maps //p' workloads/checksums.txt)
    for f in r1/maps.rust-practical.first r2/maps.rust-practical.first r2/maps_same_hash.c_gcc-practical.first; do printf '#!/bin/sh\necho 1 2\necho %s\n' "$normal" >"$1/$f" || return 1; done
    printf '#!/bin/sh\necho %s\n' "$(sed -n 's/^maps 1 //p' workloads/after_change.txt)" >"$1/r1/maps.rust-practical.changed" &&
        printf '#!/bin/sh\necho %s\n' "$2" >"$1/r2/maps.rust-practical.changed" && chmod +x "$1"/r*/*
}
attempt $T/good "$(sed -n 's/^maps 2 //p' workloads/after_change.txt)" && measure/built.sh $T/good || fail "right executables are refused"
[ "$(wc -l <$T/good/to_run.txt)" = 3 ] || fail "not each executable once: $(cat $T/good/to_run.txt)"
# The change did not arrive, or it is that of the round before.
for step in checksums after_change; do
    attempt $T/$step "$(sed -n 's/^maps //p; s/^maps 1 //p' workloads/$step.txt | head -1 | sed 's/.* //')" || exit 1
    if measure/built.sh $T/$step 2>/dev/null; then fail "an executable without its change is taken"; fi
done
mkdir $T/none
if measure/built.sh $T/none 2>/dev/null; then fail "an attempt without executables is taken"; fi
echo "the scripts for builds as expected"
