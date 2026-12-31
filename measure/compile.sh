#!/bin/sh
# The measurement of the time to compile (METHOD.md, rule 5):
#   measure/compile.sh DIRECTORY SEED
# DIRECTORY must not exist. RUSTC, ZIG, ODIN and CHIDOLI are the compilers, as for programs/build.sh;
# CORE and SAMPLER_CORE only serve the check of the machine, and the Mac needs none. In this order:
#   1. DIRECTORY/work gets a copy of the source, and programs/build.sh builds everything there once. So
#      there are the object files that all programs share, and the commands of the programs with
#      practical settings, which are repeated word for word. Only the file in which Chidoli's C compiler
#      writes down its call is left out.
#   2. DIRECTORY gets what is known before the first build that counts.
#   3. Attempts, until one is steady: ten rounds and one before them that does not count. A round
#      begins with the control, reference/orders.c. Then each program is built, in a random order:
#        empty    the same command with the source of an empty program and with a new HOME, so that no
#                 compiler has a cache
#        first    the program, with what the empty one left in the cache
#        changed  the same after the change of one number, which has another value in each round
#      The new executable never replaces an older one: that is moved away before.
#   4. After an attempt every executable must give the checksum of the workload, and after a change
#      that of workloads/after_change.txt.
# The files of the system are not removed from its memory; the round before the ten reads them.
# With REHEARSAL=1 there is one round, and no time is kept.
cd "$(dirname "$0")/.." || exit 1
[ $# = 2 ] || { echo "use: measure/compile.sh DIRECTORY SEED" >&2; exit 2; }
D=$1 SEED=$2
case $D in '' | -* | *[!A-Za-z0-9._/-]*) echo "another name for the directory, please" >&2; exit 2 ;; esac
case $SEED in '' | 0* | *[!0-9]* | ??????????*) echo "the seed is a number from 1 to 999999999" >&2; exit 2 ;; esac
unset PROGRAMS ONLY SYS PROC WAIT
stop() { echo "$1" | tee -a "$D/end.txt" >&2; exit 1; }
must() { if [ "$REHEARSAL" ]; then echo "rehearsal: $1" >&2; else stop "$1"; fi; }
limit() { sed -n "s/^$1 \\([0-9]*\\).*/\\1/p" measure/limits.txt; }
attempts=$(limit attempts) rounds=$(($(limit rounds) + 1))
[ -n "$attempts" ] && [ "$rounds" -gt 1 ] || exit 1
[ -z "$REHEARSAL" ] || attempts=1 rounds=1
mkdir -p out/measure && exec 9>>out/measure/lock || exit 1
measure/lock.sh || { echo "another measurement runs here" >&2; exit 1; }
changes=$(git status --porcelain 2>&1) || changes="this is no repository"
mkdir "$D" "$D/work" "$D/commands" || exit 1
D=$(cd "$D" && pwd)
echo "measure/compile.sh $*" >"$D/command.txt"
[ -z "$changes" ] || must "the source is not that of a commit: $changes"
tag=$(git describe --exact-match --tags 2>/dev/null) || must "the commit has no tag"
cp -R programs shared reference workloads measure "$D/work/" || exit 1
"${CC:-cc}" -std=c17 -O2 -Wall -Wextra -Werror measure/timed.c -o "$D/timed" || stop "the timer is not built"
measure/programs.sh >"$D/programs.txt" || exit 1
if [ "$(uname -s)" = Darwin ]; then
    # For machine.sh. The Mac must not go to sleep as long as this script runs.
    TOOLS=$D && export TOOLS
    "${CC:-cc}" -std=c17 -O2 -Wall -Wextra -Werror measure/counts_mac.c -o "$D/counts" || stop "the counts are not built"
    caffeinate -i -m -s -w $$ </dev/null >/dev/null 2>&1 9>&- &
fi

cd "$D/work" || exit 1
for w in $(cut -d ' ' -f 1 "$D/programs.txt" | uniq); do
    measure/clean.sh "$D/work/home" programs/build.sh "$w" >"$D/commands/$w.txt" 2>&1 || stop "not built: $w"
    cp "out/programs/$w/versions.txt" "$D/commands/$w.versions.txt" || exit 1
done
mkdir out/homes out/old || exit 1
grep -E -e '-(practical|both)$' "$D/programs.txt" >"$D/list.txt" || stop "no list"
while read -r w n; do
    # The first command is that of the program to be measured.
    c=$(sed 's/ CC_LOG=[^ ]*//; q' "out/programs/$w/log/$n.main.commands") || exit 1
    empty=$(echo "$c" | sed "s|programs/[a-z_]*/main[_0-9]*\\.\\([a-z]*\\) |measure/empty/empty.\\1 |; s|out/programs/$w/$n |out/empty |")
    case $empty in *measure/empty/empty.*" out/empty "* | *" out/empty "*measure/empty/empty.* | *=out/empty\ *measure/empty/empty.* | *measure/empty/empty.*:out/empty\ *) ;; *) stop "no command for an empty program: $w $n" ;; esac
    echo "$c" >"$D/commands/$w.$n" && echo "$empty" >"$D/commands/$w.$n.empty" || exit 1
done <"$D/list.txt"
{
    echo "commit $(git -C "$OLDPWD" rev-parse HEAD 2>/dev/null) ${tag:-without a tag}"
    echo "date $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "kernel $(uname -srvm)"
    if [ "$(uname -s)" = Darwin ]; then
        echo "system $(sw_vers -productVersion) $(sw_vers -buildVersion)"
        echo "processor $(sysctl -n machdep.cpu.brand_string), model $(sysctl -n hw.model)"
        echo "processors $(sysctl -n hw.logicalcpu), memory $(sysctl -n hw.memsize) bytes, files on $(df -Y "$D" | awk 'END { print $2 }')"
    else
        sed -n 's/^model name[[:space:]]*: /processor /p' /proc/cpuinfo | head -1
        echo "processors $(nproc), memory $(sed -n 's/^MemTotal: *//p' /proc/meminfo), files on $(df --output=fstype "$D" | tail -1)"
    fi
    echo "attempt n has the seed $SEED + n"
} >"$D/conditions.txt" || stop "the conditions were not written"
measure/machine.sh >"$D/machine.txt" 2>&1 || { cat "$D/machine.txt" >&2; must "the machine is not as it must be"; }

# Runs a command with an environment that only has PATH, HOME and what is needed for temporary files.
timed() { # workload, name, what, file of the command
    # shellcheck disable=SC2016 # the inner shell expands them
    measure/clean.sh "$home" sh -c 'eval "exec \"\$0\" \"\$1\" $3 $(cat "$2")"' "$D/timed" "$A/result" "$4" "${REHEARSAL:+--untimed}" >"$A/messages.txt" 2>&1 || broken "not started: $1 $2, $3"
    read -r status time <"$A/result"
    # Only builds.txt keeps a time, and nothing in a rehearsal.
    : >"$A/result"
    [ -z "$REHEARSAL" ] || [ "$status $time" = "$status -" ] || broken "a rehearsal took a time"
    [ "$status" = 0 ] || broken "not built: $1 $2, $3: $(tail -5 "$A/messages.txt")"
    [ "$REHEARSAL" ] || echo "$round $1 $2 $3 $time" >>"$A/builds.txt" || broken "not written: $1 $2, $3"
}
source=""
restore() {
    [ -z "$source" ] || cp out/unchanged "$source" || echo "not put back: $source" >&2
    source=""
}
broken() { echo "round $round: $1" >"$A/broken_off.txt"; stop "attempt $attempt was broken off, round $round: $1"; }
still() { [ "$REHEARSAL" ] || measure/machine.sh still >"$A/messages.txt" 2>&1 || broken "$(cat "$A/messages.txt")"; }
away() { [ ! -e "$1" ] || mv "$1" "out/old/$attempt.$round.$((moved += 1))" || broken "not moved: $1"; }
control="${CC:-cc} -std=c17 -O3 -DCAPACITY=64 -c reference/orders.c -o out/control.o"
echo "$control" >"$D/commands/control"
moved=0 attempt=1 A=""
trap 'exit 1' HUP INT TERM
trap '[ -z "$A" ] || [ -e "$A/ended" ] || [ -e "$A/broken_off.txt" ] || echo "stopped from outside, in round $round" >"$A/broken_off.txt"; restore' EXIT
while [ $attempt -le "$attempts" ]; do
    A=$D/attempt_$attempt round=0
    mkdir "$A" || exit 1
    awk -v seed=$((SEED + attempt)) -v rounds="$rounds" -f measure/order.awk "$D/list.txt" >"$A/order.txt" || broken "no order"
    while read -r r w n <&4; do
        still
        if [ "$r" != "$round" ]; then
            round=$r home=$PWD/out/homes/$attempt.$r
            mkdir "$A/r$r" "$home" || exit 1
            away out/control.o
            timed control control first "$D/commands/control"
            [ -s out/control.o ] || broken "the control made nothing"
        fi
        home=$PWD/out/homes/$attempt.$r.$w.$n
        mkdir "$home" || exit 1
        away "out/programs/$w/$n"
        away "out/programs/$w/zig-cache"
        away out/empty
        timed "$w" "$n" empty "$D/commands/$w.$n.empty"
        [ -s out/empty ] && [ -x out/empty ] || broken "no empty program: $w $n"
        timed "$w" "$n" first "$D/commands/$w.$n"
        mv "out/programs/$w/$n" "$A/r$r/$w.$n.first" || broken "no executable: $w $n"
        file=$(measure/source.sh "$w" "$n") || broken "no source: $w $n"
        measure/change.sh "$w" "$file" "$r" >out/changed || broken "not changed: $w $n"
        cp "$file" out/unchanged || broken "not kept: $file"
        source=$file # from here on restore puts it back
        cp out/changed "$source" || broken "not changed: $w $n"
        timed "$w" "$n" changed "$D/commands/$w.$n"
        restore
        cmp out/unchanged "$file" || broken "not put back: $file"
        mv "out/programs/$w/$n" "$A/r$r/$w.$n.changed" || broken "no executable after the change: $w $n"
    done 4<"$A/order.txt"
    still
    measure/built.sh "$A" "$D/list.txt" "$rounds" || broken "an executable gives another checksum"
    : >"$A/ended"
    [ -z "$REHEARSAL" ] || { echo "rehearsal: all $(wc -l <"$D/list.txt" | tr -d ' ') programs built three times as expected, no time kept"; exit 0; }
    verdict=$(awk -v D="$A" -f measure/builds.awk measure/limits.txt "$D/list.txt" "$A/builds.txt") || stop "attempt $attempt has no figures: $verdict"
    echo "attempt $attempt: $verdict" | tee -a "$D/end.txt"
    [ "$verdict" != steady ] || exit 0
    attempt=$((attempt + 1))
done
stop "no attempt was steady"
