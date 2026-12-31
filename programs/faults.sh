#!/bin/sh
# Tests the tests: puts each error of programs/faults.txt into a copy of the programs in
# out/faults, builds it and requires that programs/test.sh finds it in each program that has
# it, by the comparison that the line names. A program that does not end or is not there does
# not count as an error found. The first line changes nothing, and with it the test must
# pass. For Linux.
#   programs/faults.sh        all of them, JOBS at once
#   programs/faults.sh NAME   one of them
# With PART=2/5 every fifth one from the second on, for five jobs. Each changes nothing first.
# CHIDOLI, RUSTC, ZIG and ODIN are as for programs/build.sh, with whole paths.
cd "$(dirname "$0")/.." || exit 1
if [ $# = 0 ]; then
    mkdir -p out && grep -v '^#' programs/faults.txt | cut -d '~' -f 1 >out/faults.names || exit 1
    [ -s out/faults.names ] && [ -z "$(sort out/faults.names | uniq -d)" ] || { echo "no names, or one twice" >&2; exit 1; }
    if [ "${PART:-}" ]; then
        case $PART in [1-9]/[1-9]) ;; *) echo "PART is $PART and must be such as 1/2" >&2; exit 1 ;; esac
        awk -v part="${PART%/*}" -v of="${PART#*/}" 'NR == 1 || NR % of == part % of' out/faults.names >out/faults.part && mv out/faults.part out/faults.names || exit 1
        [ "$(wc -l <out/faults.names)" -gt 1 ] || { echo "nothing in part $PART" >&2; exit 1; }
    fi
    xargs -P "${JOBS:-$(getconf _NPROCESSORS_ONLN)}" -n 1 programs/faults.sh <out/faults.names || exit 1
    echo "all $(($(wc -l <out/faults.names) - 1)) errors found${PART:+ of part $PART}"
    exit
fi
D=out/faults/$1
line=$(grep "^$1~" programs/faults.txt) || { echo "$1: not in the list" >&2; exit 1; }
IFS='~' read -r name workload languages class file want change <<EOF
$line
EOF
fail() { echo "$name: $1" >&2; [ ! -f "$D/log" ] || head -8 "$D/log" | cut -c 1-300 >&2; exit 1; }
[ "$change" ] || fail "a field is missing"
rm -rf "${D:?}" && mkdir -p "$D" && cp -R reference shared workloads programs measure "$D/" || exit 1
sed "$change" "$file" >"$D/$file" || fail "sed failed"
! cmp -s "$file" "$D/$file" || fail "nothing was changed"
export PROGRAMS="$languages" JOBS=2
"$D/programs/build.sh" "$workload" >"$D/log" 2>&1 || fail "not built"
[ "$name" = none ] || export FAULT="$want"
"$D/programs/test.sh" "$workload" >"$D/log" 2>&1
status=$?
if [ "$name" = none ]; then
    [ $status = 0 ] || fail "status $status"
    grep -Eq "$want" "$D/log" || fail "the test does not say: $want"
else
    [ $status = 1 ] || fail "status $status"
    # 124 is a run that was too long, 126 and 127 one that did not start, 137 and 143 a kill.
    ! grep -Eq 'status (124|126|127|137|143)([^0-9]|$)|wrong times' "$D/log" || fail "a program did not run as it should"
    while read -r program; do
        case $class/$program in
        all/* | checked/*-checked) grep -Eq "^$program: $want" "$D/log" || fail "$program does not say: $want" ;;
        *) ! grep -q "^$program: " "$D/log" || fail "$program has no error" ;;
        esac
    done <"$D/out/programs/$workload/names.txt" || exit 1
fi
echo "$name: as expected"
