#!/bin/sh
# Runs a command that builds with an environment of its own, so that nothing set by the user changes
# the options or brings a cache: PATH, the compilers, TMPDIR, and HOME, a new directory.
#   measure/clean.sh HOME COMMAND...
# A compiler whose file or real file has the name of a known cache, such as ccache, is refused. Another
# script that hides a cache is not found; versions.txt of each workload says which files were used.
home=$1
shift
mkdir -p "$home" || exit 1
for c in "${CC:-cc}" "${CLANG:-clang}" "${CLANGXX:-clang++}" "${GCC:-gcc}" "${GXX:-g++}" "${RUSTC:-rustc}" "${ZIG:-zig}" "${ODIN:-odin}" "${CHIDOLI:-chidoli}"; do
    found=$(command -v "$c") || { echo "no compiler $c" >&2; exit 1; }
    real=$(readlink -f "$found") || exit 1
    case $found/$real in *ccache* | *distcc* | *icecc*) echo "$c is $real, which has a cache" >&2; exit 1 ;; esac
done
exec env -i PATH="$PATH" HOME="$home" TMPDIR=/tmp ${CC:+"CC=$CC"} ${CLANG:+"CLANG=$CLANG"} ${CLANGXX:+"CLANGXX=$CLANGXX"} ${GCC:+"GCC=$GCC"} ${GXX:+"GXX=$GXX"} \
    ${RUSTC:+"RUSTC=$RUSTC"} ${ZIG:+"ZIG=$ZIG"} ${ODIN:+"ODIN=$ODIN"} ${CHIDOLI:+"CHIDOLI=$CHIDOLI"} "$@"
