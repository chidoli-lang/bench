#!/bin/sh
# Builds the control, the empty frames of clock.c, the sampler and start into out/measure, once for a whole measurement.
#   measure/build.sh [PARTS]
# With PARTS, the directory with the object files of a workload, the empty frames get the clock from there, so
# that it is the one of the programs.
cd "$(dirname "$0")/.." || exit 1
O=out/measure
clock="programs/common/run_measure.c shared/bias.c"
[ $# = 0 ] || clock="$1/measure.o $1/bias.o"
mkdir -p $O || exit 1
"${CC:-cc}" --version || exit 1
set -x
build() { "${CC:-cc}" -std=c17 -O2 -Wall -Wextra -Werror "$@"; }
# shellcheck disable=SC2086 # two files
build measure/clock.c $clock -o $O/clock || exit 1
build measure/control.c programs/common/run_measure.c shared/bias.c -o $O/control && build measure/sampler.c -o $O/sampler || exit 1
[ "$(uname -s)" != Linux ] || build measure/start.c -o $O/start
