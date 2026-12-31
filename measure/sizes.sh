#!/bin/sh
# The size of each program (METHOD.md, rule 6): measure/sizes.sh LIST DIRECTORY
# For each line of LIST (workload, name, file, checksum) it prints workload, name, the bytes of the
# file after strip, and the names of the dynamic libraries that it needs. DIRECTORY gets the
# stripped files and must not exist.
LIST=$1 D=$2
mkdir "$D" || exit 1
while read -r w n file _; do
    strip -o "$D/$w.$n" "$file" || exit 1
    case $(uname -s) in
    Linux) libraries=$(ldd "$file" 2>&1) || case $libraries in *"not a dynamic executable"*) libraries="" ;; *) echo "$libraries" >&2; exit 1 ;; esac ;;
    *) libraries=$(otool -L "$file" | sed 1d) || exit 1 ;;
    esac
    # ldd names what the system maps into every program as well.
    echo "$w $n $(wc -c <"$D/$w.$n" | tr -d ' ') $(echo "$libraries" | awk 'NF && $1 !~ /^linux-vdso|^statically/ { n = split($1, p, "/"); print p[n] }' | LC_ALL=C sort | tr '\n' ' ')" | sed 's/ $//'
done <"$LIST"
