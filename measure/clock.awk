# awk -f measure/clock.awk RUNS     see clock.sh
# RUNS has the median and the 99th percentile of each of ten runs. Prints the median of the ten
# medians with the lowest and the highest, then the same of the percentiles.
function bad(why) { print why; wrong = 1; exit 1 }
NF != 2 || $1 !~ /^[0-9]+([.][0-9]+)?$/ || $2 !~ /^[0-9]+([.][0-9]+)?$/ || $2 + 0 < $1 + 0 { bad("no figures of a run in line " NR) }
{ for (i = 1; i <= 2; i++) { for (m = NR; m > 1 && v[i, m - 1] > $i + 0; m--) v[i, m] = v[i, m - 1]; v[i, m] = $i + 0 } }
END {
    if (wrong) exit 1
    if (NR != 10) { print "not ten runs"; exit 1 }
    for (i = 1; i <= 2; i++) printf("%.15g %.15g %.15g%s", (v[i, 5] + v[i, 6]) / 2, v[i, 1], v[i, 10], (i == 1 ? " " : "\n"))
}
