#!/bin/sh
# Prints the source files of one program, each once: measure/code_files.sh WORKLOAD LANGUAGE
# It begins with the main file and follows what each file includes or imports, without the libraries of the
# languages, and adds the C files of shared/ and programs/common/ that are linked to every measured program.
w=$1 l=$2
fail() { echo "$1" >&2; exit 1; }
case $w in orders_*) d=programs/orders ;; *) d=programs/$w ;; esac
case $l in c | cpp | zig | odin) main=$d/main.$l ;; rust) main=$d/main.rs ;; chidoli) main=$d/main.chi ;; *) fail "no language $l" ;; esac
case $w/$l in orders_*/chidoli) main=$d/main_${w#orders_}.chi ;; esac
uses() { # file
    from=${1%/*}
    case $1 in
    *.c | *.h | *.cpp | *.hpp) sed -n "s|^#include \"\\(.*\\)\".*|$from/\\1|p" "$1" ;;
    # A module lies beside the file, or where the line before says.
    *.rs) awk -v from="$from" '
        /^#\[path = "/ { split($0, x, "\""); path = x[2]; next }
        /^(pub )?mod [a-z_]+;/ { name = $NF; sub(/;/, "", name); print from "/" (path == "" ? name ".rs" : path) }
        { path = "" }' "$1" ;;
    *.zig) grep -o '@import("[^"]*")' "$1" | cut -d '"' -f 2 | while read -r m; do
            # The modules of programs/build.sh; options has the number of orders only.
            case $m in std | options) ;; run) echo programs/common/run.zig ;; task) echo programs/maps/task.zig ;; *.zig) echo "$from/$m" ;; *) echo "unknown/$m" ;; esac
        done ;;
    *.odin) sed -n 's/^import .*"\([^":]*\)"$/\1/p' "$1" | while read -r m; do ls "$from/$m/"*.odin || echo "unknown/$m"; done ;;
    *.chi) sed -n "s|^import \\([a-z_]*\\)\$|$from/\\1.chi|p" "$1" ;;
    esac
}
files="" next=$main
while [ "$next" ]; do
    new=""
    for f in $next; do
        case " $files " in *" $f "*) continue ;; esac
        [ -f "$f" ] || fail "$w $l: no file $f"
        files="$files $f"
        # a/b/../c is a/c.
        more=$(uses "$f" | sed -e ':a' -e 's|[a-z_]*/\.\./||' -e 'ta') || fail "$w $l: $f was not read"
        new="$new${more:+ $more}"
    done
    next=${new# }
done
shared="shared/bias.c programs/common/run_measure.c"
case $w in sprites) shared="$shared shared/sprites_draw.c" ;; orders_*) shared="$shared shared/orders_messages.c" ;; esac
# shellcheck disable=SC2086 # one word for each file
printf '%s\n' $files $shared
