#!/bin/sh
# Builds every program of a workload (particles_columns by default) into
# out/programs/<workload>/. commands.txt there holds every command as it ran, and
# versions.txt the compilers. Each program is linked three times, from the same source and with the same
# options, only with other files of programs/common/:
#   <name>          to be measured: prints the times and the checksum
#   <name>.check    compares the state after every frame with the reference program
#   <name>.bias     like the first, but bias is the number in BENCH_BIAS
# sprites has one executable more from the same source:
#   <name>.draw     like the first, but also gives the time of the drawing function (run_draw.c)
# spawn has one executable more, from pool_test.* and with the same options:
#   <name>.pool     does the steps of pool_steps.c with the pool of the program
# and the maps have one from map_test.*:
#   <name>.map      does the steps of map_steps.c with the map of the program
# orders_64 and orders_4096 are built from programs/orders and have one from book_test.*:
#   <name>.book     does the steps of book_steps.c with two books of the program
# The programs of sprites are linked with the drawing function too, and those of orders with
# the one that makes the messages, one object file for all.
# In <name>.check draw_check.h stands between it and the program.
# maps has two tables: `maps` builds the programs with the usual maps, and maps_same_hash
# those with the same hash function. Chidoli's is the same in both and is built once.
# guarantees is no workload: its programs call the functions of the others with forbidden
# values, see programs/guarantees.txt. Each has one executable, linked with guarantee.c.
# instructions is none either: programs/instructions.sh reads the machine code of its programs.
# It is also linked with guarantee.c. instructions_base has the options of the oldest processors.
# The end of a name is the class: "checked" (same checks) or "practical". Chidoli has
# one build, which stands in both classes.
# The compilers: CLANG, CLANGXX, GCC, GXX, RUSTC, ZIG, ODIN, CHIDOLI; all are needed. Without one,
# PROGRAMS can name the ones to build: "c cpp rust zig odin chidoli".
# ONLY=check builds only the second of the three, for programs/floats.sh.
cd "$(dirname "$0")/.." || exit 1
W=${1:-particles_columns}
S=programs/$W
case $W in orders_64 | orders_4096) S=programs/orders CAPACITY=${W#orders_} ;; instructions_base) S=programs/instructions CAPACITY="" ;; *) CAPACITY="" ;; esac
O=out/programs/$W
C=programs/common
PROGRAMS=${PROGRAMS:-c cpp rust zig odin chidoli}
CLANG=${CLANG:-clang} CLANGXX=${CLANGXX:-clang++} GCC=${GCC:-gcc} GXX=${GXX:-g++}
RUSTC=${RUSTC:-rustc} ZIG=${ZIG:-zig} ODIN=${ODIN:-odin} CHIDOLI=${CHIDOLI:-chidoli}
case $(uname -s)/$(uname -m) in
Linux/x86_64)
    CPU=-march=x86-64-v3 RUST_CPU=x86-64-v3 ZIG_CPU=x86_64_v3 ODIN_CPU=x86-64-v3
    LIBRARY=-stdlib=libstdc++ ASSERTIONS=-D_GLIBCXX_ASSERTIONS
    BACK_ENDS="clang gcc"
    ;;
Darwin/arm64)
    CPU=-mcpu=apple-m1 RUST_CPU=apple-m1 ZIG_CPU=apple_m1 ODIN_CPU=apple-m1
    LIBRARY=-stdlib=libc++ ASSERTIONS=-D_LIBCPP_HARDENING_MODE=_LIBCPP_HARDENING_MODE_FAST
    BACK_ENDS=clang
    ;;
*) echo "no options for this machine" >&2; exit 1 ;;
esac
# The same without the instructions of rule 7, to show that programs/instructions.sh sees it.
case $W/$(uname -s) in
instructions_base/Linux) CPU=-march=x86-64 RUST_CPU=x86-64 ZIG_CPU=x86_64 ODIN_CPU=x86-64 ;;
# With -march=armv8-a Clang still takes the instructions of apple-m1.
instructions_base/Darwin) CPU=-mcpu=generic RUST_CPU=generic ZIG_CPU=generic ODIN_CPU=generic ;;
esac
case " $PROGRAMS " in *" cpp "*)
    # Clang can find another GCC than $GXX, and with it another library.
    [ "$BACK_ENDS" = clang ] || LIBRARY="$LIBRARY --gcc-install-dir=$(dirname "$("$GXX" -print-libgcc-file-name)")"
    library() { echo '#include <cstddef>' | "$@" -std=c++20 -x c++ -dM -E - | grep -E '^#define (__GLIBCXX__|_GLIBCXX_RELEASE|_LIBCPP_VERSION) ' | sort; }
    # shellcheck disable=SC2086 # several options
    CXX_LIBRARY=$(library "$CLANGXX" $LIBRARY) && [ -n "$CXX_LIBRARY" ] || { echo "no C++ library found" >&2; exit 1; }
    [ "$BACK_ENDS" = clang ] || [ "$CXX_LIBRARY" = "$(library "$GXX")" ] || { echo "Clang and GCC have different C++ libraries" >&2; exit 1; }
    ;;
esac
[ -f "$S/main.cpp" ] || { echo "no workload $W" >&2; exit 2; }
rm -rf "${O:?}" && mkdir -p "$O/parts" "$O/log" || exit 1

# Writes a command so that a shell can run it again, and runs it.
run() {
    for word; do
        case $word in
        '' | *[!A-Za-z0-9_./:=+,@%-]*) printf "'%s' " "$(printf '%s' "$word" | sed "s/'/'\\\\''/g")" ;;
        *) printf '%s ' "$word" ;;
        esac
    done >>"$LOG"
    echo >>"$LOG"
    "$@"
}
{
    uname -srm
    for v in "$CLANG --version" "$CLANGXX --version" "$GCC --version" "$GXX --version" "$RUSTC --version --verbose" "$ZIG version" "$ODIN version"; do
        # shellcheck disable=SC2086 # a command with its arguments
        echo "\$ $v" && $v 2>&1 | head -8
    done
    echo "the C++ library, and what else Clang reads:" && echo "$CXX_LIBRARY"
    "$CLANGXX" -v 2>&1 | grep -E '^(Configuration file|InstalledDir)'
    echo "where they are:"
    for v in "$CLANG" "$CLANGXX" "$GCC" "$GXX" "$RUSTC" "$ZIG" "$ODIN" "$CHIDOLI"; do command -v "$v" || echo "not found: $v"; done
    # Chidoli has no command for its version; Go writes the commit into the compiler.
    echo "\$ cksum $CHIDOLI" && cksum "$(command -v "$CHIDOLI")"
    LC_ALL=C grep -a -o -E 'vcs\.(revision|modified)=[0-9a-z]+' "$(command -v "$CHIDOLI")" | sort -u || echo "commit not known"
    echo "variables that can change a build:"
    # Only these names, since the output may be public.
    env | grep -E '^(CC|CPATH|C_INCLUDE_PATH|CPLUS_INCLUDE_PATH|LIBRARY_PATH|LD_LIBRARY_PATH|COMPILER_PATH|GCC_EXEC_PREFIX|CCC_OVERRIDE_OPTIONS|SDKROOT|MACOSX_DEPLOYMENT_TARGET|SOURCE_DATE_EPOCH|RUSTFLAGS|RUSTC_BOOTSTRAP|ODIN_ROOT|ZIG_LIB_DIR|ZIG_GLOBAL_CACHE_DIR|ZIG_LOCAL_CACHE_DIR)=' | sort
} >"$O/versions.txt" 2>&1

P=$PWD/$O/parts
# The parts that are the same object files for all programs.
LOG=$O/log/0-parts.commands
# shellcheck disable=SC2086 # CPU is one word.
part() { # name, source, more arguments
    n=$1 s=$2
    shift 2
    run "$CLANG" -std=c17 -O2 -ffp-contract=off $CPU -Wall -Wextra -Werror "$@" -c "$s" -o "$O/parts/$n.o"
}
[ "$W" = sprites ] && draw=yes || draw=""
ALONE="" # whether the program is linked once, with guarantee.c
case $W in guarantees | instructions*) ALONE=yes ;; esac
third="" # whether there is an OBJECT_C
case $W in sprites | orders_*) third=yes ;; esac
R=${W%_same_hash}
[ -z "$CAPACITY" ] || R=orders
echo "typedef int nothing;" >"$P/none.c"
part guarantee $C/guarantee.c && part pool_steps $C/pool_steps.c && part map_steps $C/map_steps.c && part bias shared/bias.c && part none "$P/none.c" && part test_bias $C/test_bias.c && part measure $C/run_measure.c || exit 1
[ "$ALONE" ] || part check $C/run_check.c ${draw:+-DDRAWS} ${CAPACITY:+-DCAPACITY=$CAPACITY} -DREFERENCE_LIBRARY "-DREFERENCE=\"../../reference/$R.c\"" || exit 1

if [ "$draw" ]; then
    part third shared/sprites_draw.c && part draw $C/run_draw.c && part real_draw shared/sprites_draw.c -Dsprites_draw=real_draw || exit 1
fi
if [ "$CAPACITY" ]; then
    part third shared/orders_messages.c && part book_steps $C/book_steps.c "-DCAPACITY=$CAPACITY" -DREFERENCE_LIBRARY || exit 1
    # Zig takes a number from outside as a module.
    echo "pub const capacity = $CAPACITY;" >"$P/options.zig" && sed "s|^|# $P/options.zig: |" "$P/options.zig" >>"$LOG"
fi

# `chidoli build` has no option for the processor; it calls the compiler in CC.
for b in $BACK_ENDS; do
    [ "$b" = gcc ] && real=$GCC || real=$CLANG
    # shellcheck disable=SC2016 # the script expands them.
    # With CC_LOG the script writes down what Chidoli gives to the C compiler.
    printf '#!/bin/sh\n[ -z "$CC_LOG" ] || { printf "%%s" "%s"; for a; do printf " '"'%%s'"'" "$a"; done; echo " %s"; } >>"$CC_LOG"\nexec %s "$@" %s\n' "$real" "$CPU" "$real" "$CPU" >"$P/$b" && chmod +x "$P/$b" || exit 1
    sed "s|^|# $P/$b: |" "$P/$b" >>"$LOG"
done

# Runs a command once for each executable of KINDS. OUT stands for the executable, and
# OBJECT_A, OBJECT_B and OBJECT_C for the object files; sprites and orders have the third.
each() { # name, command
    n=$1
    shift
    LOG=$O/log/$n.$SOURCE.commands
    for kind in $KINDS; do
        c=$P/third.o
        case $kind in
        measure) out=$O/$n a=$P/measure.o b=$P/bias.o ;;
        check) out=$O/$n.check a=$P/check.o b=$P/none.o # check.o has a bias of its own, and for sprites a drawing function
            [ -z "$draw" ] || c=$P/none.o ;;
        bias) out=$O/$n.bias a=$P/measure.o b=$P/test_bias.o ;;
        draw) out=$O/$n.draw a=$P/draw.o b=$P/bias.o c=$P/real_draw.o ;;
        pool) out=$O/$n.pool a=$P/pool_steps.o b=$P/none.o ;;
        map) out=$O/$n.map a=$P/map_steps.o b=$P/none.o ;;
        guarantee) out=$O/$n a=$P/guarantee.o b=$P/none.o ;;
        book) out=$O/$n.book a=$P/book_steps.o b=$P/none.o ;;
        esac
        (
            for word; do
                shift
                word=$(printf '%s\n' "$word" | sed "s|OUT|$out|g; s|OBJECT_A|$a|g; s|OBJECT_B|$b|g; s|OBJECT_C|$c|g")
                set -- "$@" "$word"
            done
            run "$@"
        ) >"$O/log/$n.$kind" 2>&1 || {
            echo "not built: $n ($kind)" >&2
            cat "$O/log/$n.$kind" >&2
            return 1
        }
    done
}
pids=
make() {
    each "$@" &
    pids="$pids $!"
    [ "$SOURCE" != main ] || echo "$1" >>"$O/names.txt"
}
# The tests that a workload must have; without the source of one the build fails.
case $W in spawn) SOURCES="main pool_test" ;; maps*) SOURCES="main map_test" ;; orders_*) SOURCES="main book_test" ;; *) SOURCES=main ;; esac
[ -z "${ONLY:-}" ] || SOURCES=main
for SOURCE in $SOURCES; do
    case $SOURCE in main) [ "$ALONE" ] && KINDS=guarantee || KINDS=${ONLY:-measure check bias${draw:+ draw}} ;; *) KINDS=${SOURCE%_test} ;; esac
    zig_deps="--dep run" zig_modules=""
    case $W in maps*)
        [ "$SOURCE" = main ] && zig_deps="--dep task" || zig_deps="--dep test_map" zig_modules="--dep task -Mtest_map=programs/maps/test_map.zig"
        zig_modules="$zig_modules --dep run -Mtask=programs/maps/task.zig"
        ;;
    guarantees) zig_deps="--dep run --dep hash --dep same_hash" zig_modules="-Mhash=programs/maps/hash.zig -Msame_hash=programs/maps_same_hash/hash.zig" ;;
    orders_*) zig_deps="--dep run --dep options" zig_modules="-Moptions=$P/options.zig" ;;
    esac
    for class in checked practical; do
        checks="" assertions="" rust_checks=off zig_mode=fast odin_checks=false
        [ $class = checked ] && checks=-DCHECKS assertions=$ASSERTIONS rust_checks=on zig_mode=safe odin_checks=true
        rust_options="--edition 2024 -C opt-level=3 -C strip=debuginfo -C target-cpu=$RUST_CPU -C overflow-checks=$rust_checks"
        zig_options="-lc -O$zig_mode -mcpu $ZIG_CPU"
        odin_options="-file -o:speed -microarch:$ODIN_CPU -define:CHECKS=$odin_checks"
        # programs/guarantees.sh compiles some more with the same options.
        [ "$W" != guarantees ] || printf '%s\n' "$rust_options" "$zig_options" "$odin_options" >"$O/options-$class" || exit 1
        for p in $PROGRAMS; do
            case $W/$p in maps/c | maps_same_hash/chidoli) continue ;; esac # no such program
            # shellcheck disable=SC2086 # empty words must go away.
            case $p in
            c | cpp)
                for b in $BACK_ENDS; do
                    cc=$CLANG std=c17 more=""
                    [ "$b" = gcc ] && cc=$GCC
                    [ $p = cpp ] && cc=$CLANGXX std=c++20 more="$LIBRARY $assertions"
                    [ $p = cpp ] && [ "$b" = gcc ] && cc=$GXX more=$assertions
                    make "${p}_$b-$class" "$cc" -std=$std -O3 -DNDEBUG -ffp-contract=off $CPU $checks ${CAPACITY:+-DCAPACITY=$CAPACITY} $more "$S/$SOURCE.$p" OBJECT_A OBJECT_B ${third:+OBJECT_C} -o OUT
                done
                ;;
            rust) # the options that Cargo gives for --release
                make "rust-$class" "$RUSTC" $rust_options ${CAPACITY:+--cfg "capacity=\"$CAPACITY\""} \
                    "$S/$SOURCE.rs" -C link-arg=OBJECT_A -C link-arg=OBJECT_B ${third:+-C link-arg=OBJECT_C} -o OUT
                ;;
            zig)
                make "zig-$class" "$ZIG" build-exe $zig_options --cache-dir $O/zig-cache -femit-bin=OUT \
                    $zig_deps -Mroot=$S/$SOURCE.zig $zig_modules -Mrun=$C/run.zig OBJECT_A OBJECT_B ${third:+OBJECT_C}
                ;;
            odin)
                make "odin-$class" "$ODIN" build "$S/$SOURCE.odin" $odin_options ${CAPACITY:+-define:CAPACITY=$CAPACITY} \
                    "-extra-linker-flags:OBJECT_A OBJECT_B${third:+ OBJECT_C}" -out:OUT
                ;;
            chidoli)
                [ $class = checked ] || continue
                chi=$S
                if [ "$W" = guarantees ]; then
                    # Chidoli imports only from the same directory.
                    chi=$P/chi
                    mkdir -p "$chi" && cp "$S/main.chi" programs/orders/book.chi "$chi/" || exit 1
                fi
                for b in $BACK_ENDS; do
                    make "chidoli_$b-both" env "CC=$P/$b" "CC_LOG=$P/chidoli_$b.$SOURCE.txt" "$CHIDOLI" build "$chi/$SOURCE${CAPACITY:+_$CAPACITY}.chi" -o OUT --link OBJECT_A --link OBJECT_B ${third:+--link OBJECT_C}
                done
                ;;
            *) echo "no program $p" >&2; exit 2 ;;
            esac
        done
    done
done
# The hash function inside the map of Chidoli, for the test of its values.
case $W/$PROGRAMS in maps/*chidoli*)
    LOG=$O/log/chidoli_hash.commands
    {
        run env "CC=$P/clang" "$CHIDOLI" build "$S/main.chi" -o "$P/unused" --emit-c "$P/chidoli_main.c" --link "$P/measure.o" --link "$P/bias.o" &&
            run "$CLANG" -std=c17 -O2 -w "-DGENERATED=\"$P/chidoli_main.c\"" "$S/chidoli_hash.c" "$P/measure.o" "$P/bias.o" -o "$O/chidoli_hash"
    } &
    pids="$pids $!"
    ;;
esac
bad=0
for p in $pids; do wait "$p" || bad=1; done
cat "$O"/log/*.commands >"$O/commands.txt"
for b in $BACK_ENDS; do
    for SOURCE in main pool_test map_test book_test; do
        f=$P/chidoli_$b.$SOURCE.txt
        [ ! -f "$f" ] || sed "s/^/# called by chidoli_$b-both, $SOURCE: /" "$f" >>"$O/commands.txt"
    done
done
[ $bad = 0 ] || exit 1
echo "built: $(wc -l <"$O/names.txt" | tr -d ' ') programs"
