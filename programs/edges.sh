#!/bin/sh
# Tests the comparisons with the edge of the room in `sprites`. In the room of the workload no
# sprite comes to the edge, since walls stand there. So this takes them away, in a copy of the
# reference program and of all programs in out/edges, and compares the state after each frame
# as programs/test.sh does. Then each of the four comparisons is left out of the C program,
# and the test must find it. PROGRAMS and the compilers are as for programs/build.sh.
cd "$(dirname "$0")/.." || exit 1
D=out/edges
if [ $# = 2 ]; then # one program of one copy, for this script
    cd "$D/$1" || exit 1
    bad=0
    # Without a comparison a sprite goes on beyond the edge, so that program stops at the first
    # difference, one frame after the edge, before it reads outside the room.
    [ "$1" = walls ] && stops="each last" || stops=each
    for stop in $stops; do
        if [ "$stop" = last ]; then export BENCH_STOP=last; else unset BENCH_STOP; fi
        got=$(programs/limited.sh "out/programs/sprites/$2.check" 2>&1)
        status=$?
        case "$status/$got" in "0/same: 1050 frames, "*) ;; *) echo "without walls at the edge: $2: status $status: $got" | head -3; bad=1 ;; esac
    done
    exit $bad
fi
rm -rf "${D:?}" && mkdir -p "$D" || exit 1
copy() { # name
    mkdir "$D/$1" && cp -R reference shared workloads programs "$D/$1/" || exit 1
    # The room is one text of 240 characters or 12 of 20.
    perl -0777 -i -e '
        while (<>) {
            my $i = 0;
            s{([#.N]{240}|[#.N]{20})}{
                join "", map { my ($x, $y) = ($i % 20, int($i / 20)); $i++; $x == 0 || $x == 19 || $y == 0 || $y == 11 ? "." : $_ } split //, $1
            }ge;
            $i == 240 or die "$ARGV: no room, or two: $i\n";
            print;
        }' "$D/$1/reference/sprites.c" "$D/$1"/programs/sprites/main.* || exit 1
}
compare() { # name
    xargs -P "${JOBS:-$(getconf _NPROCESSORS_ONLN)}" -n 1 programs/edges.sh "$1" <"$D/$1/out/programs/sprites/names.txt"
}
copy walls
"$D/walls/programs/build.sh" sprites >"$D/walls/log" 2>&1 || { cat "$D/walls/log" >&2; exit 1; }
"$D/walls/programs/names.sh" sprites || exit 1
compare walls >&2 || exit 1
case " ${PROGRAMS:-c} " in *" c "*) ;; *) exit ;; esac
one_out() { # name, change for sed
    copy "$1"
    sed "$2" programs/sprites/main.c >"$D/$1/expected" || exit 1
    ! cmp -s programs/sprites/main.c "$D/$1/expected" || { echo "$1: nothing was changed" >&2; exit 1; }
    sed -i.old "$2" "$D/$1/programs/sprites/main.c"
    PROGRAMS=c "$D/$1/programs/build.sh" sprites >"$D/$1/log" 2>&1 || { cat "$D/$1/log" >&2; exit 1; }
    PROGRAMS=c "$D/$1/programs/names.sh" sprites || exit 1
    compare "$1" >"$D/$1/found"
    while read -r program; do
        # The comparison of the rectangles, and not a crash or a program that did not start.
        grep -Eq "edge: $program: status 1: rectangle [0-9]+: after [0-9]+ whole frames, value 0: the list differs$" "$D/$1/found" || { echo "$program without the comparison $1: nothing was found" >&2; exit 1; }
    done <"$D/$1/out/programs/sprites/names.txt"
}
# Right and at the bottom the last tile is looked at instead, since there is none behind it.
one_out left 's/if (x < 0 || y < 0)/if (y < 0)/' & a=$!
one_out top 's/if (x < 0 || y < 0)/if (x < 0)/' & b=$!
one_out right 's/if (column >= WIDTH || row >= HEIGHT)/if (column >= WIDTH) column = WIDTH - 1; if (row >= HEIGHT)/' & c=$!
one_out bottom 's/if (column >= WIDTH || row >= HEIGHT)/if (row >= HEIGHT) row = HEIGHT - 1; if (column >= WIDTH)/' & d=$!
bad=0
for p in $a $b $c $d; do wait "$p" || bad=1; done
[ $bad = 0 ] && echo "the edge of the room as expected"
exit $bad
