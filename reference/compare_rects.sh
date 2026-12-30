#!/bin/sh
# Compares the lists of rectangles that a program of `sprites` gives to
# sprites_draw with those of the reference program: every field of every rectangle,
# in the order of the list, for all frames. Usage: compare_rects.sh PROGRAM
# PROGRAM is linked with shared/sprites_draw.c built with -DSPRITES_RECORD.
# Needs reference/build.sh before. Nothing is stored: about 1.3 GB pass through two
# pipes.
[ $# = 1 ] || { echo "usage: $0 PROGRAM" >&2; exit 2; }
tools=$(dirname "$0")/../out/reference
d=$(mktemp -d) || exit 1
trap 'rm -rf "$d"' EXIT
mkfifo "$d/a" "$d/b" || exit 1
SPRITES_RECORD=$d/a "$tools/sprites_record" >"$d/a.out" 2>&1 & a=$!
SPRITES_RECORD=$d/b "$1" >"$d/b.out" 2>&1 & b=$!
# A program that ends without a call never opens its pipe; this ends the waiting.
( wait_for() { while kill -0 "$1" 2>/dev/null; do sleep 1; done; : <>"$2"; }
  wait_for $a "$d/a" & wait_for $b "$d/b" & wait ) 2>/dev/null & w=$!
"$tools/compare_rects" "$d/a" "$d/b" || { kill $a $b $w 2>/dev/null; cat "$d/b.out" >&2; exit 1; }
if ! wait $a || ! wait $b; then
    echo 'a program failed' >&2
    cat "$d/a.out" "$d/b.out" >&2
    exit 1
fi
