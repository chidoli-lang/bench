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
            printf "%d control control first %.0f\n", r, (r == 1 ? 1 : r == 6 ? slowest : 1000000000 + r)
            printf "%d w c_gcc-practical empty %.0f\n", r, t
            printf "%d w c_gcc-practical first %.0f\n", r, t + 1
            printf "%d w c_gcc-practical changed %.0f\n", r, t + 2
        } }' >$T/builds.txt
}
echo "w c_gcc-practical" >$T/programs
verdict() { awk -v D=$T -f measure/builds.awk measure/limits.txt $T/programs "${1:-$T/builds.txt}"; }
made 1100000002
[ "$(verdict)" = steady ] || fail "a control within the limit: $(verdict)"
# (r * 7) % 11 for r from 2 to 11 is 3 10 6 2 9 5 1 8 4 0.
grep -Fqx "w c_gcc-practical first | 3000004501.0 3000000001 3000010001" $T/figures.txt || fail "other figures: $(cat $T/figures.txt)"
made 1100000003
[ "$(verdict)" = "unsteady: the control took from 1000000002 to 1100000003 ns" ] || fail "a control outside the limit: $(verdict)"
made 1000000000
for wrong in '/^7 .*first/d' '/^11 w/d' '/empty/d' '/control/d' 's/^3 w c_gcc-practical first/2 w c_gcc-practical first/' '5s/[0-9]*$/-1/' '5s/[0-9]*$/0/' '5s/$/ 1/' '/^11/d' '/ w /d' 's/$/00000/' '6s/ w / v /'; do
    sed "$wrong" $T/builds.txt >$T/wrong.txt
    if cmp -s $T/builds.txt $T/wrong.txt; then fail "nothing changed: $wrong"; fi
    if verdict $T/wrong.txt >/dev/null; then fail "builds.awk takes $wrong"; fi
done

# timed.c: the status and a time, or no time in a rehearsal.
"${CC:-cc}" -std=c17 -Wall -Wextra -Werror measure/timed.c -o $T/timed || fail "the timer is not built"
timed() { # what must be in the file, arguments
    want=$1
    shift
    $T/timed $T/time "$@" && grep -Eqx -- "$want" $T/time || fail "timed: $*: $(cat $T/time)"
}
timed '0 [1-9][0-9]*' true
timed '3 [1-9][0-9]*' sh -c 'exit 3'
timed '0 -' --untimed true
timed '3 -' --untimed sh -c 'exit 3'
# Without a clock only a rehearsal goes on. That compile.sh asks for one is checked by itself.
sed 's/clock_gettime(CLOCK_MONOTONIC, &[a-z]*)/1/' measure/timed.c >$T/no_clock.c && "${CC:-cc}" -std=c17 $T/no_clock.c -o $T/timed || fail "the timer without a clock is not built"
timed '0 -' --untimed true
if $T/timed $T/time true; then fail "the timer does not read the clock"; fi

measure/sizes.sh /dev/null $T/nothing || fail "sizes.sh with an empty list"
echo "w control out/measure/control 1" >$T/list
size=$(measure/sizes.sh $T/list $T/stripped) || fail "sizes.sh ends with an error"
bytes=$(($(wc -c <$T/stripped/w.control)))
case $size in "w control $bytes ld-linux-x86-64.so.2 libc.so.6" | "w control $bytes libSystem.B.dylib") ;; *) fail "sizes.sh: $size" ;; esac
echo "w missing $T/not_there 1" >>$T/list
if measure/sizes.sh $T/list $T/stripped_2 >/dev/null 2>&1; then fail "sizes.sh takes a missing file"; fi
[ $bytes -lt "$(wc -c <out/measure/control)" ] || fail "sizes.sh does not strip"

# Two rounds of two programs: maps with the checksums of maps, and of maps_same_hash.
printf 'maps rust-practical\nmaps_same_hash c_gcc-practical\n' >$T/two
sum() { sed -n "s/^maps $1//p" "workloads/$2.txt"; }
says() { printf '#!/bin/sh\necho 1 2\necho %s\nexit %s\n' "$2" "${3:-0}" >"$1" && chmod +x "$1"; }
attempt() { # directory
    for r in 1 2; do
        mkdir -p "$1/r$r" || return 1
        for p in maps.rust-practical maps_same_hash.c_gcc-practical; do
            says "$1/r$r/$p.first" "$(sum "" checksums)" && says "$1/r$r/$p.changed" "$(sum "$r " after_change)" || return 1
        done
    done
}
attempt $T/good && measure/built.sh $T/good $T/two 2 || fail "right executables are refused"
[ "$(wc -l <$T/good/to_run.txt)" -eq 3 ] || fail "not each executable once: $(cat $T/good/to_run.txt)"
refused() { # why, directory
    if measure/built.sh "$2" "${3:-$T/two}" 2 2>/dev/null; then fail "built.sh takes $1"; fi
}
attempt $T/same && says $T/same/r2/maps.rust-practical.changed "$(sum "" checksums)" || exit 1
refused "an executable without its change" $T/same
attempt $T/before && says $T/before/r2/maps.rust-practical.changed "$(sum "1 " after_change)" || exit 1
refused "the change of the round before" $T/before
attempt $T/ends && says $T/ends/r2/maps.rust-practical.changed "$(sum "2 " after_change)" 42 || exit 1
refused "an executable that ends with an error" $T/ends
attempt $T/missing && mv $T/missing/r2/maps.rust-practical.changed $T/missing/elsewhere || exit 1
refused "an attempt without one executable" $T/missing
echo "v x-practical" >$T/other
mv $T/good $T/after_change && measure/built.sh $T/after_change $T/two 2 || fail "built.sh and a directory called after_change"
mv $T/after_change $T/good || exit 1
refused "a workload without a checksum" $T/good $T/other
: >$T/empty
refused "an empty list" $T/good $T/empty

# clean.sh: nothing of the user, and no compiler with a cache.
unset CC CLANG CLANGXX GCC GXX
got=$(CCC_OVERRIDE_OPTIONS=x RUSTC=cat ZIG=cat ODIN=cat CHIDOLI=cat measure/clean.sh $T/home env | sort | tr '\n' ' ')
[ "$got" = "CHIDOLI=cat HOME=$T/home ODIN=cat PATH=$PATH RUSTC=cat TMPDIR=/tmp ZIG=cat " ] || fail "clean.sh: $got"
printf '#!/bin/sh\n' >$T/ccache && chmod +x $T/ccache && ln -s "$PWD/$T/ccache" $T/a || exit 1
for c in CC CLANG CLANGXX GCC GXX RUSTC ZIG ODIN CHIDOLI; do
    if why=$(env RUSTC=cat ZIG=cat ODIN=cat CHIDOLI=cat "$c=$T/a" measure/clean.sh $T/home true 2>&1); then fail "clean.sh takes ccache as $c"; fi
    case $why in *"which has a cache") ;; *) fail "clean.sh: $why" ;; esac
done
echo "the scripts for builds as expected"
