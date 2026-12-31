#!/bin/sh
# The size of each program (METHOD.md, rule 6): measure/sizes.sh LIST DIRECTORY
# For each line of LIST (workload, name, file, checksum) it prints workload, name, the bytes of the
# file after strip, and the names of the dynamic libraries that it needs. DIRECTORY gets the
# stripped files and must not exist. The programs run without the environment of the user, so ldd does too.
LIST=$1 D=$2
export LC_ALL=C
fail() { echo "$1" >&2; exit 1; }
mkdir "$D" || exit 1
while read -r w n file _; do
    strip -o "$D/$w.$n" "$file" || exit 1
    bytes=$(wc -c <"$D/$w.$n") || exit 1
    bytes=$((bytes))
    [ $bytes -gt 0 ] || fail "$w $n: no size"
    case $(uname -s) in
    Linux)
        libraries=$(env -i PATH="$PATH" LC_ALL=C ldd "$file" 2>&1) || case $libraries in *"not a dynamic executable"*) libraries="" ;; *) fail "$w $n: $libraries" ;; esac
        ;;
    *)
        libraries=$(otool -L "$file") || exit 1
        libraries=$(echo "$libraries" | sed 1d) || exit 1
        ;;
    esac
    case $libraries in *"not found"*) fail "$w $n: $libraries" ;; esac
    # Without what ldd names although the system puts it into every program.
    names=$(echo "$libraries" | awk 'NF && $1 !~ /^linux-vdso|^statically/ { n = split($1, p, "/"); print p[n] }') || exit 1
    names=$(echo "$names" | sort) || exit 1
    # shellcheck disable=SC2086 # one word for each library
    echo $w $n $bytes $names || exit 1
done <"$LIST"
