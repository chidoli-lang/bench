# The farthest values of an attempt in which every program is the control:
#   awk -v on=SYSTEM -v reference=N -f measure/control_runs.awk RUNS [CORES]
#   awk -v part=2 -v builds=N -f measure/control_runs.awk BUILDS
# RUNS and CORES are runs.txt and cores.txt of evaluate.sh, and BUILDS has the times of the control of the builds, in groups of eleven. Each line begins with the name of the limit in limits.txt
# that it is for. A limit must let all of these pass, since they are the same program.
# "-" is a value that nobody knows.
function abs(v) { return v < 0 ? -v : v }
function middle(k, i,    j, m, v, count) { # the median of value[k, i, 1 to rounds]
    for (j = 1; j <= rounds; j++) {
        v = value[k, i, j]
        if (v == "-") continue
        for (m = count++; m > 0 && s[m] > v + 0; m--) s[m + 1] = s[m]
        s[m + 1] = v + 0
    }
    return count ? (s[int((count + 1) / 2)] + s[int(count / 2) + 1]) / 2 : "-"
}
function bad(why) { print why; wrong = 1; exit 1 }
function known(v, count) { return count ? v : "-" }
BEGIN { if (part != 2 && reference + 0 <= 0) bad("no reference") }
part == 2 {
    if ($0 !~ /^[1-9][0-9]*$/) bad("another line " FNR)
    if (NR % 11 == 1) next
    if (NR % 11 == 2) { fastest_build[++groups] = $1 + 0; slowest_build[groups] = $1 + 0 }
    if ($1 + 0 < fastest_build[groups]) fastest_build[groups] = $1 + 0
    if ($1 + 0 > slowest_build[groups]) slowest_build[groups] = $1 + 0
    next
}
FNR == 1 { file++ }
file == 2 {
    if ($4 == "-") { unknown++; next }
    if (shares++ == 0 || $4 + 0 < share) share = $4 + 0
    for (i = 50; i < 100; i += 5) if ($4 + 0 < i) under[i]++
    if ($5 != "-") { if (rates++ == 0 || $5 + 0 < slowest) slowest = $5 + 0; if ($5 + 0 > fastest) fastest = $5 + 0 }
    next
}
NF != 15 { bad("another line " FNR) }
{
    k = $2 " " $3
    if (!(k in runs)) name[++programs] = k
    n = ++runs[k]
    if (n > rounds) rounds = n
    value[k, 4, n] = $4
    value[k, 9, n] = $9
    away = 100 * ($4 - reference) / reference
    if (abs(away) > abs(farthest)) farthest = away
    if (k == "control control" && abs(away) > abs(control)) control = away
    if ($9 != "-") clocked[k]++
    if (NR == 1 || $7 + 0 < fewest) fewest = $7 + 0
    if ($13 != "-" && (!warm++ || $13 + 0 > hottest)) hottest = $13 + 0
    if ($14 != "-" && (!warnings++ || $14 + 0 > warned)) warned = $14 + 0
    if ($15 == "-") no_pressure++
    else if ($15 == 255) short_pressure++
    else if (!pressures++ || $15 + 0 > pressed) pressed = $15 + 0
}
END {
    if (wrong) exit 1
    if (part == 2) {
        if (NR < 11 || NR != builds || NR % 11) { print "not all builds"; exit 1 }
        for (i = 1; i <= groups; i++) printf "control_build_percent: attempt %d, the slowest of ten builds %.2f%% more than the fastest\n", i, 100 * (slowest_build[i] - fastest_build[i]) / fastest_build[i]
        exit
    }
    if (on != "Linux" && on != "Darwin") { print "no system"; exit 1 }
    if (!("control control" in runs) || programs < 2) { print "no control or no copies"; exit 1 }
    printf "control_percent: the control of a round is at most %.2f%% from the reference, any run %.2f%%\n", control, farthest
    for (p = 1; p <= programs; p++) {
        figure[p] = middle(name[p], 4)
        clock = middle(name[p], 9)
        for (j = 1; j <= rounds; j++) {
            v = value[name[p], 9, j]
            if (v != "-" && 100 * (clock - v) / clock > below) below = 100 * (clock - v) / clock
        }
    }
    if (on == "Linux") {
        for (p = 1; p <= programs; p++) if (p == 1 || clocked[name[p]] + 0 < runs_known) runs_known = clocked[name[p]] + 0
        printf "clock_percent: a run is at most %s below the others of its program\n", known(sprintf("%.2f%%", below), runs_known)
        printf "clock_samples: at least %d in a run\nclock_runs: at least %d of %d runs of a program have a clock rate\n", fewest, runs_known, rounds
    }
    # The control itself is in no table: it always runs first.
    for (p = 1; p <= programs; p++) for (q = p + 1; q <= programs; q++) {
        if (name[p] == "control control" || name[q] == "control control") continue
        pairs++
        low = figure[p] < figure[q] ? figure[p] : figure[q]
        apart = 100 * abs(figure[p] - figure[q]) / low
        if (apart > widest) widest = apart
        less = more = 0
        for (j = 1; j <= rounds; j++) {
            away = value[name[p], 4, j] - value[name[q], 4, j]
            if (away < 0) less++
            if (away > 0) more++
        }
        if (less == rounds || more == rounds) { ordered++; if (apart > most) most = apart }
    }
    printf "apart_percent: %d pairs, at most %.2f%% apart; %d of them have the same order in every round, at most %.2f%% apart\n", pairs, widest, ordered, most
    if (on == "Darwin") {
        if (shares + unknown != programs * rounds) { print "not the cores of every run"; exit 1 }
        printf "fast_percent: a run is at least %s of its time on the fast cores, %d of %d runs not known\n", known(sprintf("%.1f%%", share), shares), unknown, shares + unknown
        line = "fast_percent: runs under"
        for (i = 50; i < 100; i += 5) line = line sprintf(" %d%%: %d%s", i, under[i], (i < 95 ? "," : ""))
        print line
        printf "mean clock rate of a run on the fast cores: %s to %s kHz\n", known(sprintf("%.0f", slowest), rates), known(sprintf("%.0f", fastest), rates)
        printf "heat: highest warning %s, highest pressure %s; the pressure of %d runs is not known, and in %d it changed for a moment\n", known(warned, warnings), known(pressed, pressures), no_pressure, short_pressure
    }
    if (warm) printf "temperature: at most %.1f degrees\n", hottest / 1000
}
