#!/bin/sh
# Tests the tests: puts each error of programs/faults.txt into a copy of the programs in
# out/faults, builds it and requires that programs/test.sh finds it and says what the line
# says. The first line changes nothing, and with it the test must pass. For Linux.
#   programs/faults.sh        all of them, JOBS at once
#   programs/faults.sh NAME   one of them
# CHIDOLI, RUSTC, ZIG and ODIN are as for programs/build.sh, with whole paths.
cd "$(dirname "$0")/.." || exit 1
if [ $# = 0 ]; then
    mkdir -p out && grep -v '^#' programs/faults.txt | cut -d '~' -f 1 >out/faults.names || exit 1
    [ -s out/faults.names ] && [ -z "$(sort out/faults.names | uniq -d)" ] || { echo "no names, or one twice" >&2; exit 1; }
    xargs -P "${JOBS:-$(getconf _NPROCESSORS_ONLN)}" -n 1 programs/faults.sh <out/faults.names || exit 1
    echo "all $(($(wc -l <out/faults.names) - 1)) errors found"
    exit
fi
D=out/faults/$1
line=$(grep "^$1~" programs/faults.txt) || { echo "$1: not in the list" >&2; exit 1; }
IFS='~' read -r name workload languages file want change <<EOF
$line
EOF
fail() { echo "$name: $1" >&2; [ ! -f "$D/log" ] || tail -5 "$D/log" >&2; exit 1; }
rm -rf "${D:?}" && mkdir -p "$D" && cp -R reference shared workloads programs "$D/" || exit 1
sed "$change" "$file" >"$D/$file" || fail "sed failed"
! cmp -s "$file" "$D/$file" || fail "nothing was changed"
export PROGRAMS="$languages" JOBS=2
"$D/programs/build.sh" "$workload" >"$D/log" 2>&1 || fail "not built"
"$D/programs/test.sh" "$workload" >"$D/log" 2>&1
status=$?
[ $status = 0 ] && passed=yes || passed=no
[ "$name" = none ] && right=yes || right=no
[ "$passed" = "$right" ] || fail "status $status"
grep -Eq "$want" "$D/log" || fail "the test does not say: $want"
echo "$name: as expected"
rm -rf "${D:?}"
