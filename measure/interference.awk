# awk -f measure/interference.awk measure/limits.txt MEDIANS     see interference.sh
# MEDIANS has twenty lines: "with" or "without", and the median of that run.
FNR == 1 { file++ }
file == 1 { if ($1 == "machine_percent") most = $2 + 0; next }
$2 !~ /^[0-9]+([.][0-9]+)?$/ { bad = 1; exit }
{
    x = $2 + 0
    for (m = n[$1]++; m > 0 && v[$1, m] > x; m--) v[$1, m + 1] = v[$1, m]
    v[$1, m + 1] = x
}
END {
    if (bad || n["with"] != 10 || n["without"] != 10 || !most) { print "not ten medians of each kind"; exit 1 }
    a = (v["with", 5] + v["with", 6]) / 2
    b = (v["without", 5] + v["without", 6]) / 2
    away = a < b ? b - a : a - b
    printf "%s %.15g %.15g\n", (away * 100 <= (a < b ? a : b) * most ? "accepted" : "refused"), a, b
}
