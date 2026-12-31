#!/bin/sh
# Copies the programs to be measured, which programs/build.sh has built, into a directory of their own,
# so that no later build changes them, and prints them, one in each line: workload, name, file, checksum.
#   measure/list.sh DIRECTORY SUMS [draw]
# They must be exactly those of measure/programs.sh, and those of SUMS, which has the sha256 of each
# file from before its tests. With "draw" they are the programs of sprites that measure the drawing function.
D=$1 SUMS=$2 kind=${3:+.$3}
fail() { echo "$1" >&2; exit 1; }
mkdir "$D" || exit 1
measure/programs.sh >"$D/must_run.txt" || exit 1
for w in $(cut -d ' ' -f 1 "$D/must_run.txt" | uniq); do
    sed -n "s/^$w //p" "$D/must_run.txt" | LC_ALL=C sort >"$D/$w.want"
    LC_ALL=C sort "out/programs/$w/names.txt" | cmp -s - "$D/$w.want" || fail "$w: other programs than measure/programs.sh"
done
while read -r w n; do
    [ -z "$kind" ] || [ "$w" = sprites ] || continue
    checksum=$(sed -n "s/^${w%_same_hash} //p" workloads/checksums.txt)
    [ -n "$checksum" ] || fail "no checksum for $w"
    cp "out/programs/$w/$n$kind" "$D/$w.$n" || fail "not built: $w $n$kind"
    [ "$(sha256sum <"$D/$w.$n" | cut -d ' ' -f 1)  out/programs/$w/$n$kind" = "$(grep "  out/programs/$w/$n$kind\$" "$SUMS")" ] || fail "changed since its tests: $w $n$kind"
    echo "$w $n $D/$w.$n $checksum"
done <"$D/must_run.txt"
