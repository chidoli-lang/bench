# Sets the samples of sampler.c beside the frames of a program:
#   awk -v column=N -f measure/samples.awk OUTPUT_OF_THE_PROGRAM SAMPLES
# Prints three numbers: how many samples ended before the first frame began, how many overlap
# at least one measured frame, and how many began after the last frame ended. Only samples with a
# value in this column (3 is the first file) count. A sample that lies wholly between two frames
# is in none of them. The first 50 frames are not measured.
function bad(why) { print why; wrong = 1; exit 1 }
FNR == 1 { file++ }
file == 1 && FNR <= 1050 {
    if ($0 !~ /^[0-9]+ [0-9]+$/) bad("a frame of another form in line " FNR)
    from[++frames] = $1 + 0
    to[frames] = $1 + $2
    if (frames > 1 && from[frames] < to[frames - 1]) bad("a frame that begins before the last one ended in line " FNR)
    next
}
file == 1 { next }
{
    if (NF < column || $1 !~ /^[0-9]+$/ || $2 !~ /^[0-9]+$/ || $2 + 0 < $1 + 0 || $1 + 0 < last) bad("a sample of another form in line " FNR)
    last = $2 + 0
    if (!at) at = 51
    if ($column !~ /^-?[0-9]+$/) next
    if ($2 + 0 < from[1]) before++
    if ($1 + 0 > to[1050]) after++
    # Samples and frames are in the order of time, so the search goes on where it was.
    while (at <= 1050 && to[at] < $1 + 0) at++
    if (at <= 1050 && from[at] <= $2 + 0) inside++
}
END {
    if (wrong) exit 1
    if (frames != 1050 || file != 2) { print "not 1,050 frames and some samples"; exit 1 }
    print before + 0, inside + 0, after + 0
}
