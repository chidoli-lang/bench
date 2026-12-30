#!/bin/sh
# Tests what the programs of a class guarantee: with every line of programs/guarantees.txt
# each program built by "programs/build.sh guarantees" must answer the permitted values and
# refuse the forbidden ones, and it must say why.
#   programs/guarantees.sh         all programs, JOBS at once
#   programs/guarantees.sh NAME    one of them
# In the class "practical" it asks for what stays on there: a request for too much room is
# refused in each language but Zig, and an index outside in Rust and Odin. Other forbidden values
# are not tried, since what they do is not defined, or in Rust is to wrap.
cd "$(dirname "$0")/.." || exit 1
O=out/programs/guarantees
# A room that the types refuse: programs/guarantees/room/* must be compiled with 100 and then
# find room for 100 objects, and must not be compiled with the other number, for this reason.
room() { # language, file, message, number
    for number in 100 "$4"; do
        out=$O/room/$1_$2_$number src=programs/guarantees/room/$2
        rm -f "$out"
        case $1 in
        rust)
            echo "$number" >"$out.txt"
            ROOM=$PWD/$out.txt "${RUSTC:-rustc}" --edition 2024 "$src.rs" -o "$out" ;;
        zig)
            echo "pub const room = $number;" >"$out.options.zig"
            case $2 in pool) module=programs/spawn/pool.zig ;; map) module=programs/maps/hash.zig name=hash ;; esac
            "${ZIG:-zig}" build-exe -lc --cache-dir $O/zig-cache -femit-bin="$out" --dep "${name:-pool}" --dep options "-Mroot=$src.zig" "-M${name:-pool}=$module" "-Moptions=$out.options.zig" ;;
        odin) "${ODIN:-odin}" build "$src.odin" -file "-define:ROOM=$number" "-out:$out" ;;
        esac >"$out.log" 2>&1
        status=$?
        if [ "$number" = 100 ]; then
            [ $status = 0 ] || { echo "$1: the $2 with room for 100 was not compiled: $(head -5 "$out.log")" >&2; return 1; }
            programs/limited.sh "$out" >"$out.log" 2>&1
            status=$?
            [ $status = 100 ] || { echo "$1: the $2 with room for 100: status $status: $(head -5 "$out.log")" >&2; return 1; }
        else
            [ $status != 0 ] || { echo "$1: a $2 with room for $number was compiled" >&2; return 1; }
            grep -Eq "$3" "$out.log" || { echo "$1: the $2 with room for $number: another reason: $(head -5 "$out.log")" >&2; return 1; }
        fi
    done
}
if [ $# = 0 ]; then
    [ -s $O/names.txt ] || { echo "first programs/build.sh guarantees" >&2; exit 1; }
    programs/names.sh guarantees || exit 1
    mkdir -p $O/room || exit 1
    pids=
    grep -q '^rust' $O/names.txt && { room rust pool "mismatched|out of range for .u32." 4294967297 & pids="$pids $!"; }
    grep -q '^zig' $O/names.txt && { room zig pool "type 'u32' cannot represent integer value '4294967297'" 4294967297 & pids="$pids $!"; }
    grep -q '^zig' $O/names.txt && { room zig map "type 'u32' cannot represent integer value '4294967297'" 4294967297 & pids="$pids $!"; }
    grep -q '^odin' $O/names.txt && { room odin pool "Cannot convert numeric value '-100' .* to 'uint'" -101 & pids="$pids $!"; }
    for p in $pids; do wait "$p" || exit 1; done
    xargs -P "${JOBS:-$(getconf _NPROCESSORS_ONLN)}" -n 1 programs/guarantees.sh <$O/names.txt || exit 1
    echo "all $(wc -l <$O/names.txt | tr -d ' ') programs as expected"
    exit
fi
n=$1 language=${1%%[-_]*} class=${1##*-} bad=0 tried=0
fail() { echo "$n: $name: $1" >&2; bad=1; }
run() { # value
    got=$(GUARANTEE_CASE=$number GUARANTEE_VALUE=$1 LIMIT=60 programs/limited.sh "$O/$n" 2>"$O/$n.stop")
    status=$?
}
says() { # kind, name, value
    case $language/$1/$2/$3 in
    # The number of the reason depends on the request in Chidoli: below 0, or too large.
    chidoli/room/*/-*) echo '^stop\[R0501\] .*: negative (allocation count|arena capacity)$' && return ;;
    chidoli/room/room_arena/*) echo '^stop\[R0502\] .*: arena budget exceeded$' && return ;;
    chidoli/room/*) echo '^stop\[R0503\] .*: allocation (request does not fit in i64|needs [0-9]+ bytes, [0-9]+ bytes remain)$' && return ;;
    c/room/room_pool/-* | c/room/room_list/* | c/room/room_growing_list/*) echo '^no room for so many$' && return ;;
    c/room/room_pool/*) echo '^no pool with this room$' && return ;;
    c/room/*) echo '^no map with this room$' && return ;;
    # What is checked by hand says so; the rest is a check of the library.
    cpp/bounds/simd_* | cpp/bounds/part_*) echo '^index outside$' && return ;;
    zig/room/room_list/* | zig/room/room_growing_list/*) echo '^error: OutOfMemory$' && return ;;
    # The number of bytes can overflow before the memory is asked for, or be too large for it.
    zig/room/room_columns/*) echo '^error: OutOfMemory$|panic: integer overflow$' && return ;;
    zig/room/*) echo 'panic: integer (overflow|does not fit in destination type)$' && return ;;
    cpp/room/room_list/* | cpp/room/room_growing_list/*) echo 'std::(length_error|bad_alloc)' && return ;;
    odin/room/room_own_map/*) echo 'panic: no map with this room$' && return ;;
    odin/room/room_columns/*) echo 'panic: no memory$' && return ;;
    odin/room/*/-*) echo ' Invalid (slice length|map capacity|dynamic array parameters) for make: ' && return ;;
    odin/room/*) echo 'panic: no memory$' && return ;;
    rust/room/room_map/*) echo '^Hash table capacity overflow$' && return ;;
    rust/room/*) echo '^capacity overflow$' && return ;;
    esac
    case $language/$1 in
    c/overflow | cpp/overflow) echo '^integer overflow( in a multiplication)?$' ;;
    rust/overflow) echo '^attempt to (add|subtract|multiply|negate) with overflow$|^integer overflow: TryFromIntError' ;;
    zig/overflow) echo 'panic: (integer overflow|integer does not fit in destination type|attempt to cast negative value to unsigned integer)$' ;;
    odin/overflow) echo 'panic: integer overflow( in a multiplication)?$' ;;
    chidoli/overflow) echo '^stop\[(R0101\] .*: integer overflow|R0104\] .*: conversion out of range)$' ;;
    c/bounds | c/full) echo '^index outside$' ;;
    cpp/bounds) echo "Assertion '__(n|pos) < (this->size\(\)|this->_M_len|_Nm)' failed" ;;
    rust/bounds) echo '^index out of bounds: |^range (start|end) index .* out of range|^slice index starts at' ;;
    zig/bounds) echo 'panic: (index out of bounds: |start index [0-9]+ is larger than end index)' ;;
    odin/bounds) echo ' (Bounds check failed|Invalid slice indices): .* is out of range ' ;;
    chidoli/bounds) echo '^stop\[R0201\] .*: index out of bounds$' ;;
    cpp/room) echo 'std::length_error' ;;
    zig/full) echo 'panic: reached unreachable code$' ;;
    chidoli/full) echo '^stop\[R0504\] .*: list is full$' ;;
    *) echo "no message for $language/$1" >&2; echo '^$' ;;
    esac
}
while IFS='~' read -r number name kind languages permitted forbidden; do
    case $number in '#'*) continue ;; esac
    case " $languages " in
    *" $language "*) ;;
    *)
        run 0
        [ "$status/$got" = 3/ ] || fail "the list does not say that this language has it"
        continue
        ;;
    esac
    for pair in $permitted; do
        run "${pair%%=*}"
        [ "$status/$got" = "0/${pair#*=}" ] || fail "${pair%%=*} gives '$got' and must give ${pair#*=}, status $status: $(head -3 "$O/$n.stop" | tr '\n' ' ')"
        tried=$((tried + 1))
    done
    case $class/$language/$kind in practical/zig/*) continue ;; practical/*/room | practical/rust/bounds | practical/odin/bounds) ;; practical/*) continue ;; esac
    for value in $forbidden; do
        want=$(says "$kind" "$name" "$value")
        run "$value"
        tried=$((tried + 1))
        [ -z "$got" ] || fail "$value must be refused and gives $got"
        # How each language ends itself: 134 is abort, 132 and 133 are a trap. So a crash, a run
        # that was too long and one that did not start are no refusal.
        case $language/$status in
        c/134 | cpp/134 | zig/134 | rust/101 | chidoli/101 | odin/132 | odin/133) ;;
        zig/1) [ "$kind" = room ] || fail "$value: status $status" ;;
        cpp/133) # The library on a Mac stops without a word. What is checked by hand does not.
            case $(uname -s)/$kind/$name in Darwin/bounds/simd_* | Darwin/bounds/part_*) ;; Darwin/bounds/*) [ -s "$O/$n.stop" ] || continue ;; esac
            fail "$value: status $status"
            ;;
        *) fail "$value: status $status" ;;
        esac
        grep -Eq "$want" "$O/$n.stop" || fail "$value: another message, status $status: $(head -4 "$O/$n.stop" | tr '\n' ' ' | cut -c 1-300)"
    done
done <programs/guarantees.txt
[ $tried -gt 50 ] || fail "only $tried values"
exit $bad
