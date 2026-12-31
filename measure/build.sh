#!/bin/sh
# Builds the control, the empty frames of clock.c, the sampler and start into out/measure, once for a whole measurement.
cd "$(dirname "$0")/.." || exit 1
O=out/measure
mkdir -p $O || exit 1
"${CC:-cc}" --version || exit 1
set -x
build() { "${CC:-cc}" -std=c17 -O2 -Wall -Wextra -Werror "$@"; }
build measure/control.c programs/common/run_measure.c shared/bias.c -o $O/control && build measure/clock.c programs/common/run_measure.c shared/bias.c -o $O/clock && build measure/sampler.c -o $O/sampler || exit 1
[ "$(uname -s)" != Linux ] || build measure/start.c -o $O/start
