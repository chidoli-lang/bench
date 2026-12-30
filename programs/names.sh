#!/bin/sh
# Compares the programs that programs/build.sh made for a workload with those that must be
# there: every compiler and class of the languages asked for (PROGRAMS), each once.
#   programs/names.sh WORKLOAD
cd "$(dirname "$0")/.." || exit 1
W=$1 O=out/programs/$1
[ "$(uname -s)" = Linux ] && c="clang gcc" || c=clang
for p in ${PROGRAMS:-c cpp rust zig odin chidoli}; do
    case $W/$p in maps/c | maps_same_hash/chidoli) continue ;; esac # no such program
    case $p in
    c | cpp) for b in $c; do echo "${p}_$b-checked" && echo "${p}_$b-practical"; done ;;
    chidoli) for b in $c; do echo "chidoli_$b-both"; done ;;
    *) echo "$p-checked" && echo "$p-practical" ;;
    esac
done | LC_ALL=C sort >"$O/names.want"
[ -s "$O/names.want" ] || { echo "no programs are asked for" >&2; exit 1; }
LC_ALL=C sort "$O/names.txt" >"$O/names.got" || exit 1
diff "$O/names.want" "$O/names.got" || { echo "other programs than expected" >&2; exit 1; }
