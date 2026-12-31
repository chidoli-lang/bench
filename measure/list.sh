#!/bin/sh
# Copies the programs to be measured, which programs/build.sh has built, into a directory of their own,
# so that no later build changes them, and prints them, one in each line: workload, name, file, checksum.
#   measure/list.sh DIRECTORY
# They must be exactly those of measure/programs.txt.
D=$1
fail() { echo "$1" >&2; exit 1; }
mkdir "$D" || exit 1
for w in $(cut -d ' ' -f 1 measure/programs.txt | uniq); do
    sed -n "s/^$w //p" measure/programs.txt | LC_ALL=C sort >"$D/$w.want"
    LC_ALL=C sort "out/programs/$w/names.txt" | cmp -s - "$D/$w.want" || fail "$w: other programs than in measure/programs.txt"
done
while read -r w n; do
    checksum=$(sed -n "s/^${w%_same_hash} //p" workloads/checksums.txt)
    [ -n "$checksum" ] || fail "no checksum for $w"
    cp "out/programs/$w/$n" "$D/$w.$n" || fail "not built: $w $n"
    echo "$w $n $D/$w.$n $checksum"
done <measure/programs.txt
