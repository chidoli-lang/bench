# awk -f measure/drawing.awk FRAMES DRAWS     see drawing.sh
# FRAMES is the output of a program and DRAWS the nanoseconds of the drawing function in each
# frame. Prints its share of the measured frames in percent: median, lowest and highest.
# With -v quiet=1 it only looks whether the numbers can be right.
function bad(why) { print why; wrong = 1; exit 1 }
FNR == 1 { file++ }
file == 1 { if (FNR <= 1050) time[FNR] = $2 + 0; next }
$0 !~ /^[0-9]+$/ { bad("no time of a call in line " FNR) }
{
    calls++
    if ($1 + 0 > time[FNR]) bad("the call of frame " FNR - 1 " is longer than the frame")
    if (FNR <= 50) next
    if ($1 + 0 == 0) bad("the call of frame " FNR - 1 " takes no time")
    x = $1 * 100 / time[FNR]
    for (m = n++; m > 0 && v[m] > x; m--) v[m + 1] = v[m]
    v[m + 1] = x
}
END {
    if (wrong) exit 1
    if (calls != 1050) { print "not 1,050 calls"; exit 1 }
    if (!quiet) printf "%.2f %.2f %.2f\n", (v[500] + v[501]) / 2, v[1], v[n]
}
