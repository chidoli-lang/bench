# The order of the runs: awk -v seed=N -v rounds=N -f measure/order.awk LIST
# Prints each line of LIST once in each round, with the round in front, in a new random order. The
# same seed gives the same order with every awk, since the random numbers are computed here:
# x = x * 48271 mod (2^31 - 1), and the shuffle of Fisher and Yates.
function random(n) { x = x * 48271 % 2147483647; return int(x / 2147483647 * n) + 1 }
{ line[NR] = $0 }
END {
    if (seed !~ /^[1-9][0-9]*$/ || seed + 0 >= 2147483647 || rounds < 1 || NR < 1) {
        print "order.awk: seed, rounds or list"
        exit 1
    }
    x = seed + 0
    # The first numbers after a small seed are small too.
    for (i = 0; i < 10; i++) random(1)
    for (r = 1; r <= rounds; r++) {
        for (i = NR; i > 1; i--) { j = random(i); t = line[i]; line[i] = line[j]; line[j] = t }
        for (i = 1; i <= NR; i++) print r, line[i]
    }
}
