#!/bin/sh
# Prints the programs to be measured, which programs/build.sh has built, one in each line: workload,
# name, file, checksum.
for w in ${WORKLOADS:-spawn particles_columns maps maps_same_hash particles_lanes sprites orders_64 orders_4096}; do
    programs/names.sh "$w" || exit 1
    checksum=$(sed -n "s/^${w%_same_hash} //p" workloads/checksums.txt)
    [ -n "$checksum" ] || { echo "no checksum for $w" >&2; exit 1; }
    while read -r n; do
        [ -x "out/programs/$w/$n" ] || { echo "not built: $w $n" >&2; exit 1; }
        echo "$w $n out/programs/$w/$n $checksum"
    done <"out/programs/$w/names.txt" || exit 1
done
