# Sets the samples of sampler.c beside the frames of a program:
#   awk -v column=N -f measure/samples.awk OUTPUT_OF_THE_PROGRAM SAMPLES
# Prints three numbers: how many samples ended before the first frame began, how many overlap
# at least one measured frame, and how many began after the last frame ended. Only samples with a
# value in this column (3 is the first file) count. A sample that lies wholly between two frames
# is in none of them. The first 50 frames are not measured.
# With -v list=1 it prints instead the values of those that overlap a measured frame.
# With -v covers=1 it prints the values of those that tell something about the measured frames when a sample
# speaks for the time since the last one too: all from the first measured frame on, with the first one after the
# last frame. With covers=all it also prints "-" for each of them without a value.
# Times are taken from the second in which the first frame began: a number of awk is exact only up to
# 2^53, and the clock is beyond that in nanoseconds after 104 days.
function since(t,    n) {
    n = length(t) - 9
    if (n <= 0) return t - base * 1e9
    return (substr(t, 1, n) - base) * 1e9 + substr(t, n + 1)
}
function bad(why) { print why; wrong = 1; exit 1 }
FNR == 1 { file++ }
file == 1 && FNR <= 1050 {
    if ($0 !~ /^[0-9]+ [0-9]+$/) bad("a frame of another form in line " FNR)
    if (FNR == 1) base = length($1) > 9 ? substr($1, 1, length($1) - 9) : 0
    from[++frames] = since($1)
    to[frames] = from[frames] + $2
    if (frames > 1 && from[frames] < to[frames - 1]) bad("a frame that begins before the last one ended in line " FNR)
    next
}
file == 1 { next }
{
    begun = since($1)
    ended = since($2)
    if (NF < column || $1 !~ /^[0-9]+$/ || $2 !~ /^[0-9]+$/ || ended < begun || FNR > 1 && begun < last) bad("a sample of another form in line " FNR)
    last = ended
    if (covers) {
        if (ended >= from[51] && !behind && ($column ~ /^-?[0-9]+$/ || covers == "all")) print $column
        if (begun > to[1050]) behind = 1
        next
    }
    if (!at) at = 51
    if ($column !~ /^-?[0-9]+$/) next
    if (ended < from[1]) before++
    if (begun > to[1050]) after++
    # Samples and frames are in the order of time, so the search goes on where it was.
    while (at <= 1050 && to[at] < begun) at++
    if (at <= 1050 && from[at] <= ended) { inside++; if (list) print $column }
}
END {
    if (wrong) exit 1
    if (frames != 1050 || file != 2) { print "not 1,050 frames and some samples"; exit 1 }
    if (!list && !covers) print before + 0, inside + 0, after + 0
}
