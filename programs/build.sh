#!/bin/sh
# Builds every program of a workload (particles_columns by default) into
# out/programs/<workload>/. commands.txt there holds every command as it ran, and
# versions.txt the compilers. Each program is linked three times, from the same source and with the same
# options, only with other files of programs/common/:
#   <name>          to be measured: prints the times and the checksum
#   <name>.check    compares the state after every frame with the reference program
#   <name>.bias     like the first, but bias is the number in BENCH_BIAS
# The end of a name is the class: "checked" (same checks) or "practical". Chidoli has
# one build, which stands in both classes.
# The compilers: CLANG, CLANGXX, GCC, GXX, RUSTC, ZIG, ODIN, CHIDOLI; all are needed. Without one,
# PROGRAMS can name the ones to build: "c cpp rust zig odin chidoli".
cd "$(dirname "$0")/.." || exit 1
W=${1:-particles_columns}
S=programs/$W
O=out/programs/$W
C=programs/common
PROGRAMS=${PROGRAMS:-c cpp rust zig odin chidoli}
CLANG=${CLANG:-clang} CLANGXX=${CLANGXX:-clang++} GCC=${GCC:-gcc} GXX=${GXX:-g++}
RUSTC=${RUSTC:-rustc} ZIG=${ZIG:-zig} ODIN=${ODIN:-odin} CHIDOLI=${CHIDOLI:-chidoli}
case $(uname -s)/$(uname -m) in
Linux/x86_64)
    CPU=-march=x86-64-v3 RUST_CPU=x86-64-v3 ZIG_CPU=x86_64_v3 ODIN_CPU=x86-64-v3
    ASSERTIONS=-D_GLIBCXX_ASSERTIONS
    BACK_ENDS="clang gcc"
    ;;
Darwin/arm64)
    CPU=-mcpu=apple-m1 RUST_CPU=apple-m1 ZIG_CPU=apple_m1 ODIN_CPU=apple-m1
    ASSERTIONS=-D_LIBCPP_HARDENING_MODE=_LIBCPP_HARDENING_MODE_FAST
    BACK_ENDS=clang
    ;;
*) echo "no options for this machine" >&2; exit 1 ;;
esac
[ -f "$S/main.c" ] || { echo "no workload $W" >&2; exit 2; }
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
echo "typedef int nothing;" >"$P/none.c"
part bias shared/bias.c && part none "$P/none.c" && part test_bias $C/test_bias.c && part measure $C/run_measure.c &&
    part check $C/run_check.c -DREFERENCE_LIBRARY "-DREFERENCE=\"../../reference/$W.c\"" || exit 1

# `chidoli build` has no option for the processor; it calls the compiler in CC.
for b in $BACK_ENDS; do
    [ "$b" = gcc ] && real=$GCC || real=$CLANG
    # shellcheck disable=SC2016 # the script expands them.
    # With CC_LOG the script writes down what Chidoli gives to the C compiler.
    printf '#!/bin/sh\n[ -z "$CC_LOG" ] || echo "%s $* %s" >>"$CC_LOG"\nexec %s "$@" %s\n' "$real" "$CPU" "$real" "$CPU" >"$P/$b" && chmod +x "$P/$b" || exit 1
    sed "s|^|# $P/$b: |" "$P/$b" >>"$LOG"
done

# Runs a command three times. OUT stands for the executable, and A and B for the
# two object files.
three() { # name, command
    n=$1
    shift
    LOG=$O/log/$n.commands
    for kind in measure check bias; do
        case $kind in
        measure) out=$O/$n a=$P/measure.o b=$P/bias.o ;;
        check) out=$O/$n.check a=$P/check.o b=$P/none.o ;; # check.o has a bias of its own
        bias) out=$O/$n.bias a=$P/measure.o b=$P/test_bias.o ;;
        esac
        (
            for word; do
                shift
                word=$(printf '%s\n' "$word" | sed "s|OUT|$out|g; s|OBJECT_A|$a|g; s|OBJECT_B|$b|g")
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
make() { three "$@" & pids="$pids $!"; echo "$1" >>"$O/names.txt"; }
for class in checked practical; do
    checks="" assertions="" rust_checks=off zig_mode=fast odin_checks=false
    [ $class = checked ] && checks=-DCHECKS assertions=$ASSERTIONS rust_checks=on zig_mode=safe odin_checks=true
    for p in $PROGRAMS; do
        # shellcheck disable=SC2086 # empty words must go away.
        case $p in
        c | cpp)
            for b in $BACK_ENDS; do
                cc=$CLANG std=c17 more=""
                [ "$b" = gcc ] && cc=$GCC
                [ $p = cpp ] && cc=$CLANGXX std=c++20 more=$assertions
                [ $p = cpp ] && [ "$b" = gcc ] && cc=$GXX
                make "${p}_$b-$class" "$cc" -std=$std -O3 -DNDEBUG -ffp-contract=off $CPU $checks $more "$S/main.$p" OBJECT_A OBJECT_B -o OUT
            done
            ;;
        rust) # the options that Cargo gives for --release
            make "rust-$class" "$RUSTC" --edition 2024 -C opt-level=3 -C strip=debuginfo -C target-cpu=$RUST_CPU -C overflow-checks=$rust_checks \
                "$S/main.rs" -C link-arg=OBJECT_A -C link-arg=OBJECT_B -o OUT
            ;;
        zig)
            make "zig-$class" "$ZIG" build-exe -lc -O$zig_mode -mcpu $ZIG_CPU --cache-dir $O/zig-cache -femit-bin=OUT \
                --dep run -Mroot=$S/main.zig -Mrun=$C/run.zig OBJECT_A OBJECT_B
            ;;
        odin)
            make "odin-$class" "$ODIN" build "$S" -o:speed -microarch:$ODIN_CPU -define:CHECKS=$odin_checks \
                "-extra-linker-flags:OBJECT_A OBJECT_B" -out:OUT
            ;;
        chidoli)
            [ $class = checked ] || continue
            for b in $BACK_ENDS; do
                make "chidoli_$b-both" env "CC=$P/$b" "CC_LOG=$P/chidoli_$b.txt" "$CHIDOLI" build "$S/main.chi" -o OUT --link OBJECT_A --link OBJECT_B
            done
            ;;
        *) echo "no program $p" >&2; exit 2 ;;
        esac
    done
done
bad=0
for p in $pids; do wait "$p" || bad=1; done
cat "$O"/log/*.commands >"$O/commands.txt"
for b in $BACK_ENDS; do
    [ ! -f "$P/chidoli_$b.txt" ] || sed "s/^/# called by chidoli_$b-both: /" "$P/chidoli_$b.txt" >>"$O/commands.txt"
done
[ $bad = 0 ] || exit 1
echo "built: $(wc -l <"$O/names.txt" | tr -d ' ') programs"
