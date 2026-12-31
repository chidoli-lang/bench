#!/bin/sh
# Prints a source with the change for the second build (rule 5): the number that the page of the
# workload names gets its STEPth next value.
#   measure/change.sh WORKLOAD FILE STEP [TIMES]
# The number must stand in FILE exactly TIMES times, once if it is not given.
case $1 in
spawn) number=17 values="18 19 20 21 22 23 24 25 26 27 28" ;;
particles_*) number=0.016 values="0.017 0.018 0.019 0.020 0.021 0.022 0.023 0.024 0.025 0.026 0.027" ;;
maps*) number=7 values="9 11 13 15 17 19 21 23 25 27 29" ;;
sprites) number=15 values="16 17 18 19 20 21 22 23 24 25 26" ;;
orders*) number=31 values="33 35 37 39 41 43 45 47 49 51 53" ;;
*) echo "no number for $1" >&2; exit 1 ;;
esac
value=$(echo "$values" | cut -d ' ' -f "$3") && [ -n "$value" ] || exit 1
awk -v number="$number" -v value="$value" -v many="$4" '
{
    line = $0
    done = ""
    # A place where no letter, digit, point or _ stands before it and no digit or point after it.
    while (i = index(line, number)) {
        before = i == 1 ? substr(done, length(done)) : substr(line, i - 1, 1)
        after = substr(line, i + length(number), 1)
        whole = before !~ /[A-Za-z0-9_.]/ && after !~ /[0-9.]/
        found += whole
        done = done substr(line, 1, i - 1) (whole ? value : number)
        line = substr(line, i + length(number))
    }
    print done line
}
END { exit found != (many == "" ? 1 : many) }' "$2" || { echo "$2: $number does not stand there as often as it must" >&2; exit 1; }
