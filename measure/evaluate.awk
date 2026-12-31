# See evaluate.sh. Fields of runs.txt: 1 round, 2 workload, 3 program, 4 median, 5 99th percentile,
# 6 memory, 7 samples, 8 to 10 clock rate, 11 to 13 temperature, 14 highest thermal warning, 15 highest thermal
# pressure. Only the Mac has the last two, and it has no clock rate, so no rule about that holds there.
# On the Mac cores.txt comes before runs.txt: 1 round, 2 workload, 3 program, 4 share on the fast cores, 5 mean
# clock rate there, which programs.txt has in place of the clock rate. A pressure of 255 came and went between two
# samples, and nobody knows how high it was.
function bad(why) { print why; failed = 1; exit 1 }
# The values of field i of program k, in rising order in s[1] to s[count], without those not recorded.
function sorted(k, i,    j, m, v) {
    count = 0
    for (j = 1; j <= rounds; j++) {
        v = value[k, i, j]
        if (v == "-") continue
        v += 0
        for (m = count++; m > 0 && s[m] > v; m--) s[m + 1] = s[m]
        s[m + 1] = v
    }
}
function median() { return count ? (s[int((count + 1) / 2)] + s[int(count / 2) + 1]) / 2 : "-" }
function text(v) { return v == "-" ? v : sprintf("%.15g", v) }
function three(k, i) {
    sorted(k, i)
    return count ? text(median()) " " text(s[1]) " " text(s[count]) : "- - -"
}
# Of the runs: the median of their medians, the lowest of their lowest, the highest of their highest.
function range(k, i,    low, high) {
    sorted(k, i); low = count ? s[1] : "-"
    sorted(k, i + 2); high = count ? s[count] : "-"
    sorted(k, i + 1)
    return text(median()) " " text(low) " " text(high)
}
function highest(k, i) { sorted(k, i); return count ? text(s[count]) : "-" }
function unsteady(why) { reasons = reasons "\n  " why }
# checked: the same checks; practical: practical settings. A program of the class both is in both. The
# map of Chidoli takes no other hash function, so its program of maps is in the tables of
# maps_same_hash too (programs/README.md).
function in_table(k, w, t,    x) {
    split(k, x, " ")
    return (x[1] == w || w == "maps_same_hash" && k ~ /^maps chidoli_/) && (k ~ ("-" t "$") || k ~ /-both$/)
}

FNR == 1 { file++ }
file == 1 { if ($1 !~ /^#/) limit[$1] = $2 + 0; next }
file == 2 && on == "Darwin" { share[$2 " " $3, $1] = $4; value[$2 " " $3, "mean", $1] = $5; next }
NF != 15 { bad("runs.txt: line " FNR) }
{
    for (i = 4; i <= 15; i++) if ($i !~ /^[0-9]+([.][0-9]+)?$/ && !(i > 7 && $i ~ /^(-|-[0-9]+([.][0-9]+)?)$/)) bad("runs.txt: line " FNR)
    k = $2 " " $3
    if (!(k in runs)) name[++programs] = k
    n = ++runs[k]
    if ($1 + 0 != n) bad("runs.txt: a round of " k " is missing or twice")
    for (i = 4; i <= 15; i++) value[k, i, n] = $i
    if (n > rounds) rounds = n
    if (!($2 in seen)) { seen[$2] = 1; workload[++workloads] = $2 }
}
END {
    if (failed) exit 1
    if (reference + 0 <= 0 || !("control control" in runs)) { print "no reference or no control"; exit 1 }
    if (on != "Linux" && on != "Darwin") { print "no system"; exit 1 }
    if (rounds != limit["rounds"]) { print "not " limit["rounds"] " rounds"; exit 1 }
    for (p = 1; p <= programs; p++) if (runs[name[p]] != rounds) { print "runs.txt: a round of " name[p] " is missing"; exit 1 }

    out = D "/programs.txt"
    print "# workload program | median lowest highest | 99th percentile lowest highest | memory lowest highest | clock rate" (on == "Darwin" ? ", the mean of each run on the fast cores," : "") " lowest highest | temperature lowest highest | thermal pressure highest" >out
    for (p = 1; p <= programs; p++) {
        k = name[p]
        print k " | " three(k, 4) " | " three(k, 5) " | " three(k, 6) " | " (on == "Darwin" ? three(k, "mean") : range(k, 8)) " | " range(k, 11) " | " (highest(k, 15) == 255 ? "unknown" : highest(k, 15)) >out
        sorted(k, 4)
        figure[k] = median()
        for (j = 1; j <= rounds; j++) if (value[k, 14, j] != "-" && value[k, 14, j] + 0 > 0) unsteady(k ": the system warned of heat in round " j)
        if (on == "Darwin") {
            for (j = 1; j <= rounds; j++) {
                v = value[k, 15, j]
                if (v == "-") unsteady(k ": the thermal pressure of round " j " was not recorded")
                else if (v == 255) unsteady(k ": the thermal pressure changed for a moment in round " j ", to a level that is not known")
                else if (v + 0 > 0) unsteady(k ": the thermal pressure was above nominal in round " j)
                v = share[k, j]
                if (v !~ /^[0-9]/) unsteady(k ": not known on which cores round " j " was")
                else if (v + 0 < limit["fast_percent"]) unsteady(k ": round " j " was on the fast cores for only " v "%")
            }
            continue
        }
        sorted(k, 9)
        if (count < limit["clock_runs"]) unsteady(k ": the clock rate of only " count " runs was recorded")
        for (j = 1; j <= rounds; j++) {
            v = value[k, 9, j]
            if (v != "-" && v + 0 < median() * (1 - limit["clock_percent"] / 100)) unsteady(k ": the clock rate of round " j " is too low")
        }
    }
    for (j = 1; j <= rounds; j++) {
        away = value["control control", 4, j] - reference
        if ((away < 0 ? -away : away) > reference * limit["control_percent"] / 100) unsteady("control: the median of round " j " is too far from the reference")
    }
    print (reasons == "" ? "steady" : "unsteady" reasons) >(D "/verdict.txt")

    out = D "/pairs.txt"
    print "# table, workload, the two programs, the faster one first if they are told apart" >out
    split("checked practical", table, " ")
    for (w = 1; w <= workloads; w++) for (t = 1; t <= 2; t++) for (p = 1; p <= programs; p++) for (q = p + 1; q <= programs; q++) {
        a = name[p]
        b = name[q]
        split(a, x, " ")
        split(b, y, " ")
        if (!in_table(a, workload[w], table[t]) || !in_table(b, workload[w], table[t])) continue
        less = more = 0
        for (j = 1; j <= rounds; j++) {
            away = value[a, 4, j] - value[b, 4, j]
            if (away < 0) less++
            if (away > 0) more++
        }
        apart = "not told apart: " (x[2] < y[2] ? x[2] " " y[2] : y[2] " " x[2])
        if (less == rounds && figure[b] - figure[a] > figure[a] * limit["apart_percent"] / 100) apart = "told apart: " x[2] " " y[2]
        if (more == rounds && figure[a] - figure[b] > figure[b] * limit["apart_percent"] / 100) apart = "told apart: " y[2] " " x[2]
        print table[t], workload[w], apart >out
    }
}
