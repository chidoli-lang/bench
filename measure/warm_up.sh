# shellcheck shell=sh disable=SC2034
# The warm-up of METHOD.md, for interference.sh and attempt.sh, which read this file. The control runs again and again
# for the time in limits.txt, or for WARM_UP seconds, and at least once, so that the processor is as warm as later.
# These runs are in no figure.
#   warm_up COMMAND     calls COMMAND with the name of each run, control_1 and so on; COMMAND ends the script if a run
#                       fails. If the warm-up itself fails, the status is 1 and warm_why says why.
warm_up() {
    warm_seconds=${WARM_UP:-$(sed -n 's/^warm_up_seconds \([0-9]*\).*/\1/p' measure/limits.txt)}
    case $warm_seconds in '' | *[!0-9]*) warm_why="no time for the warm-up"; return 1 ;; esac
    warm_runs=0 warm_began=""
    while :; do
        warm_now=$(date +%s) || warm_now=""
        case $warm_now in '' | *[!0-9]*) warm_why="no clock for the warm-up"; return 1 ;; esac
        warm_began=${warm_began:-$warm_now}
        # These are whole seconds, so one more makes sure that the time is over.
        [ $warm_runs = 0 ] || [ $((warm_now - warm_began)) -le "$warm_seconds" ] || return 0
        warm_runs=$((warm_runs + 1))
        "$1" "control_$warm_runs"
    done
}
