# The figures of rule 5:
#   awk -v D=DIRECTORY -f measure/builds.awk measure/limits.txt LIST builds.txt
# LIST has workload and name of each program. Fields of builds.txt: round, workload, program, what
# (empty, first or changed), nanoseconds. Every program must have each of the three once in each
# round, and the control one "first". Round 1 does not count. DIRECTORY/figures.txt gets the median, the
# lowest and the highest of the others. It prints "steady", or "unsteady" with the fastest and the
# slowest build of the control.
function bad(why) { if (!failed) print why; failed = 1; exit 1 }
FNR == 1 { file++ }
file == 1 { if ($1 !~ /^#/) limit[$1] = $2 + 0; next }
file == 2 {
    name[++names] = $1 " " $2 " empty"
    name[++names] = $1 " " $2 " first"
    name[++names] = $1 " " $2 " changed"
    next
}
# Up to 13 digits, more than two hours, 100 times as much is still exact.
NF != 5 || $1 !~ /^[0-9]+$/ || $5 !~ /^[1-9][0-9]*$/ || length($5) > 13 { bad("builds.txt: line " FNR) }
{
    k = $2 " " $3 " " $4
    if ($1 + 0 != ++runs[k]) bad("builds.txt: a round of " k " is missing or twice")
    lines++
    if ($1 + 0 > 1) {
        n = runs[k] - 1
        for (m = n; m > 1 && time[k, m - 1] > $5 + 0; m--) time[k, m] = time[k, m - 1]
        time[k, m] = $5 + 0
    }
}
END {
    if (failed) exit 1
    rounds = limit["rounds"]
    most = limit["control_build_percent"]
    if (!rounds || !most || !names) bad("no limits or no programs")
    name[++names] = "control control first"
    for (i = 1; i <= names; i++) if (runs[name[i]] != rounds + 1) bad("builds.txt: not every round of " name[i])
    if (lines != names * (rounds + 1)) bad("builds.txt: builds of programs that are not in the list")
    out = D "/figures.txt"
    print "# workload program build | median lowest highest, nanoseconds" >out
    for (i = 1; i <= names; i++) {
        k = name[i]
        printf "%s | %.1f %.0f %.0f\n", k, (time[k, int((rounds + 1) / 2)] + time[k, int(rounds / 2) + 1]) / 2, time[k, 1], time[k, rounds] >out
    }
    if (close(out)) { print "not written"; exit 1 }
    if (100 * time[k, rounds] > (100 + most) * time[k, 1]) printf "unsteady: the control took from %.0f to %.0f ns\n", time[k, 1], time[k, rounds]
    else print "steady"
}
