# The figures of rule 5: awk -v D=DIRECTORY -f measure/builds.awk measure/limits.txt builds.txt
# Fields of builds.txt: round, workload, program, what (empty, first or changed), nanoseconds.
# Round 1 does not count. DIRECTORY/figures.txt gets the median, the lowest and the highest of the
# others. It prints "steady", or "unsteady" with the slowest and the fastest build of the control.
function bad(why) { print why; failed = 1; exit 1 }
$1 ~ /^#/ { next }
FNR == NR { limit[$1] = $2 + 0; next }
NF != 5 || $1 !~ /^[0-9]+$/ || $4 !~ /^(empty|first|changed)$/ || $5 !~ /^[1-9][0-9]*$/ { bad("builds.txt: line " FNR) }
{
    k = $2 " " $3 " " $4
    if (!(k in runs)) name[++names] = k
    if ($1 + 0 != ++runs[k]) bad("builds.txt: a round of " k " is missing or twice")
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
    if (!rounds || !most || !("control control first" in runs)) bad("no limits or no control")
    print "# workload program build | median lowest highest, nanoseconds" >(D "/figures.txt")
    for (i = 1; i <= names; i++) {
        k = name[i]
        if (runs[k] != rounds + 1) bad("builds.txt: a round of " k " is missing")
        split(k, part, " ")
        for (j = split("empty first changed", kind, " "); j; j--) if (part[1] != "control" && !((part[1] " " part[2] " " kind[j]) in runs)) bad("builds.txt: no " kind[j] " build of " part[1] " " part[2])
        printf "%s | %.1f %.0f %.0f\n", k, (time[k, int((rounds + 1) / 2)] + time[k, int(rounds / 2) + 1]) / 2, time[k, 1], time[k, rounds] >(D "/figures.txt")
    }
    k = "control control first"
    if (100 * time[k, rounds] > (100 + most) * time[k, 1]) printf "unsteady: the control took from %.0f to %.0f ns\n", time[k, 1], time[k, rounds]
    else print "steady"
}
