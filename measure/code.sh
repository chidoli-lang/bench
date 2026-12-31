#!/bin/sh
# The amount of code (METHOD.md, rule 6): measure/code.sh [PROCESSOR]
# For each workload and language of measure/programs.txt one line: workload, language, and the tokens of the
# parts shared by all, of the checks written by hand, of the pools and maps written by hand, of the task, and the sum
# of the last three. One source stands for both classes and all compilers of a language.
# PROCESSOR is x86_64 or aarch64, that of this machine if it is left out.
cd "$(dirname "$0")/.." || exit 1
P=${1:-$(uname -m)}
case $P in x86_64 | aarch64) ;; arm64) P=aarch64 ;; *) echo "no processor $P" >&2; exit 2 ;; esac
sed 's/[_-][^ ]*$//; s/^\([^ ]*\) \([a-z]*\).*/\1 \2/' measure/programs.txt | awk '!seen[$0]++' | while read -r w l; do
    files=$(measure/code_files.sh "$w" "$l") || exit 1
    # shellcheck disable=SC2086 # one word for each file
    counts=$(awk -v processor="$P" -f measure/code.awk $files) || { echo "$w $l: $counts" >&2; exit 1; }
    echo "$w $l $counts" | awk 'NF != 6 { exit 1 } { print $0, $4 + $5 + $6 }' || exit 1
done
