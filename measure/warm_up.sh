# shellcheck shell=sh
# The warm-up of METHOD.md, for interference.sh and attempt.sh, which read this file. The control runs again and again
# for the time in limits.txt, or for WARM_UP seconds, and at least once, so that the processor is as warm as later.
# These runs are in no figure.
#   warm_up COMMAND     calls COMMAND with the name of each run, control_1 and so on; COMMAND ends the script if a run fails
warm_up() {
    warm_seconds=${WARM_UP:-$(sed -n 's/^warm_up_seconds \([0-9]*\).*/\1/p' measure/limits.txt)}
    [ -n "$warm_seconds" ] || { echo "no time for the warm-up" >&2; exit 1; }
    warm_runs=0 warm_began=$(date +%s)
    while [ $warm_runs = 0 ] || [ $(($(date +%s) - warm_began)) -lt "$warm_seconds" ]; do
        warm_runs=$((warm_runs + 1))
        "$1" "control_$warm_runs"
    done
}
