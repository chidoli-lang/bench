# The farthest values of an attempt in which every program is the control:
#   awk -v reference=N -f measure/control_runs.awk RUNS [CORES]
# RUNS and CORES are runs.txt and cores.txt of evaluate.sh. Each line begins with the name of the limit in limits.txt
# that it is for. A limit must let all of these pass, since they are the same program.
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
FNR == 1 { file++ }
file == 2 {
    if ($4 == "-") { unknown++; next }
    if (shares++ == 0 || $4 + 0 < share) share = $4 + 0
    for (i = 50; i < 100; i += 5) if ($4 + 0 < i) under[i]++
    if ($5 != "-") { if (rates++ == 0 || $5 + 0 < slowest) slowest = $5 + 0; if ($5 + 0 > fastest) fastest = $5 + 0 }
    next
}
NF != 15 { print "another line " FNR; wrong = 1; exit 1 }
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
    if ($9 != "-") { if (!clocked++ || $7 + 0 < fewest) fewest = $7 + 0 } else unclocked++
    if ($13 != "-" && (!warm++ || $13 + 0 > hottest)) hottest = $13 + 0
    if ($14 != "-" && $14 + 0 > warned) warned = $14 + 0
    if ($15 != "-" && $15 + 0 > pressed) pressed = $15 + 0
}
END {
    if (wrong) exit 1
    if (reference + 0 <= 0 || !("control control" in runs) || programs < 2) { print "no reference, control or copies"; exit 1 }
    printf "control_percent: the control of a round is at most %.2f%% from the reference, any run %.2f%%\n", control, farthest
    for (p = 1; p <= programs; p++) {
        figure[p] = middle(name[p], 4)
        clock = middle(name[p], 9)
        for (j = 1; j <= rounds; j++) {
            v = value[name[p], 9, j]
            if (v != "-" && 100 * (clock - v) / clock > below) below = 100 * (clock - v) / clock
        }
    }
    if (clocked) printf "clock_percent: a run is at most %.2f%% below the others of its program\nclock_samples: at least %d in a run\n", below, fewest
    printf "clock_runs: %d of %d runs without a clock rate\n", unclocked, programs * rounds
    for (p = 1; p <= programs; p++) for (q = p + 1; q <= programs; q++) {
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
    if (shares) {
        printf "fast_percent: a run is at least %.1f%% of its time on the fast cores, %d of %d runs not known\n", share, unknown, shares + unknown
        line = "fast_percent: runs under"
        for (i = 50; i < 100; i += 5) line = line sprintf(" %d%%: %d%s", i, under[i], (i < 95 ? "," : ""))
        print line
        printf "mean clock rate of a run on the fast cores: %.0f to %.0f kHz\n", slowest, fastest
    }
    if (warm) printf "temperature: at most %.1f degrees\n", hottest / 1000
    printf "heat: highest warning %d, highest pressure %d\n", warned, pressed
}
