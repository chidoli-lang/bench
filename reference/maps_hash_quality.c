// Prints workloads/maps_hash_quality.txt: how well the forms of the hash function in
// workloads/maps.md spread the 100,000 keys over places and marks, beside random
// numbers. It counts only whole numbers, so that every compiler gives the same.
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { COUNT = 100000, MISSES = COUNT / 4, SEEDS = 20, GROUP = 16 };

static uint32_t key_of(uint32_t i) {
    uint32_t x = i * UINT32_C(0x9E3779B1);
    x ^= x >> 15;
    x *= UINT32_C(0x85EBCA77);
    return x ^ x >> 13;
}
static uint32_t h_of(uint32_t k) { return (k ^ UINT32_C(0x83348E50)) * (k ^ UINT32_C(0xEA583743)); }
static uint32_t turned(uint32_t h) { return h >> 24 | (h >> 8 & 0xFF00) | (h << 8 & 0xFF0000) | h << 24; }
static uint64_t random_of(uint32_t k, uint64_t seed) { // splitmix64
    uint64_t z = k + (seed + 1) * UINT64_C(0x9E3779B97F4A7C15);
    z = (z ^ z >> 30) * UINT64_C(0xBF58476D1CE4E5B9);
    z = (z ^ z >> 27) * UINT64_C(0x94D049BB133111EB);
    return z ^ z >> 31;
}

enum Form { RANDOM, LOW, HIGH, MIXED };
static uint64_t hash(enum Form f, uint64_t seed, uint32_t k) {
    uint32_t h = h_of(k), r = turned(h);
    switch (f) {
    case RANDOM: return random_of(k, seed);
    case LOW: return (uint64_t)r << 32 | r;
    case HIGH: return (uint64_t)h << 32 | h;
    default: return (uint64_t)h << 32 | r;
    }
}

struct Numbers {
    int64_t places;            // different places of the keys
    int64_t least, most;       // keys with the rarest and the commonest mark
    int64_t pairs, same;       // two keys with one place; those with one mark too
    int64_t mpairs, msame;     // the same for a missing key and a key of the map
    int64_t seen, false_marks; // marks looked at for all lookups; wrong ones that fit
};

// Places from the lowest `bits` bits, or from the highest if `top`; marks from the
// highest 7 bits. A map that takes the highest bits as the place gets no mark here.
static struct Numbers count(enum Form f, uint64_t seed, int bits, int top) {
    static uint64_t all[COUNT + MISSES], slot[1 << 18];
    static uint8_t used[1 << 18];
    static int32_t first[1 << 18], after[COUNT];
    int64_t size = INT64_C(1) << bits, mask = size - 1, marks[128] = {0};
    struct Numbers n = {0};
#define PLACE(v) ((int64_t)(top ? (v) >> (64 - bits) : (v) & (uint64_t)mask))
#define MARK(v) ((v) >> 57)
    for (int64_t i = 0; i < COUNT; i++) all[i] = hash(f, seed, key_of((uint32_t)i));
    for (int64_t i = 0; i < MISSES; i++) all[COUNT + i] = hash(f, seed, key_of((uint32_t)(COUNT + 4 * i)));
    memset(first, -1, sizeof first);
    for (int32_t i = 0; i < COUNT; i++) {
        int64_t p = PLACE(all[i]);
        n.places += first[p] < 0;
        marks[MARK(all[i])]++;
        for (int32_t j = first[p]; j >= 0; j = after[j]) {
            n.pairs++;
            n.same += MARK(all[j]) == MARK(all[i]);
        }
        after[i] = first[p];
        first[p] = i;
    }
    for (int64_t i = COUNT; i < COUNT + MISSES; i++) {
        for (int32_t j = first[PLACE(all[i])]; j >= 0; j = after[j]) {
            n.mpairs++;
            n.msame += MARK(all[j]) == MARK(all[i]);
        }
    }
    n.least = COUNT;
    for (int i = 0; i < 128; i++) {
        if (marks[i] < n.least) n.least = marks[i];
        if (marks[i] > n.most) n.most = marks[i];
    }
    // A table that looks at 16 marks at once, from the place on, and goes on by 16,
    // 32, 48 and so on until 16 with a free one: a common way to use marks.
    memset(used, 0, sizeof used);
    for (int64_t i = 0; i < COUNT; i++) {
        int64_t p = PLACE(all[i]), by = 0, at = -1;
        while (at < 0) {
            for (int64_t k = 0; k < GROUP && at < 0; k++) {
                if (!used[(p + k) & mask]) at = (p + k) & mask;
            }
            by += GROUP;
            p += by;
        }
        used[at] = 1;
        slot[at] = all[i]; // the hash value stands for the key
        after[i] = (int32_t)at;
    }
    for (int64_t i = 0; i < COUNT + MISSES; i++) {
        // The lookups of a frame: three quarters of the keys, and the missing ones.
        if (i < COUNT && i % 4 == 0) continue;
        int64_t p = PLACE(all[i]), by = 0;
        for (int found = 0, free_one = 0; !found && !free_one;) {
            for (int64_t k = 0; k < GROUP; k++) {
                int64_t at = (p + k) & mask;
                if (!used[at]) {
                    free_one = 1;
                } else if (i < COUNT && at == after[i]) {
                    found = 1;
                } else {
                    n.seen++;
                    n.false_marks += MARK(slot[at]) == MARK(all[i]);
                }
            }
            by += GROUP;
            p += by;
        }
    }
    return n;
}

// 128 * part / whole in hundredths: 100 means one in 128, as with random marks.
static int64_t rate(int64_t part, int64_t whole) { return whole ? (part * 12800 + whole / 2) / whole : 0; }

static void line(const char *name, int bits, int top, struct Numbers n) {
    printf("%-22s 2^%d %6" PRId64, name, bits, n.places);
    if (!top) {
        printf(" %5" PRId64 " %5" PRId64 " %6" PRId64 " %6" PRId64 " %6" PRId64, n.least, n.most, rate(n.same, n.pairs),
               rate(n.msame, n.mpairs), rate(n.false_marks, n.seen));
    } else {
        printf("     -     -      -      -      -");
    }
    printf("\n");
}

static int by_size(const void *a, const void *b) {
    int64_t x = *(const int64_t *)a, y = *(const int64_t *)b;
    return (x > y) - (x < y);
}

int main(void) {
    printf("form                 places   used least  most  place missing false\n");
    for (int bits = 17; bits <= 18; bits++) {
        int64_t v[6][SEEDS];
        for (int s = 0; s < SEEDS; s++) {
            struct Numbers n = count(RANDOM, (uint64_t)s, bits, 0);
            int64_t all[6] = {n.places, n.least, n.most, rate(n.same, n.pairs), rate(n.msame, n.mpairs), rate(n.false_marks, n.seen)};
            for (int i = 0; i < 6; i++) v[i][s] = all[i];
        }
        for (int i = 0; i < 6; i++) qsort(v[i], SEEDS, sizeof v[i][0], by_size);
        const char *names[] = {"random, least of 20", "random, median", "random, most of 20"};
        const int which[] = {0, SEEDS / 2, SEEDS - 1};
        for (int k = 0; k < 3; k++) {
            int s = which[k];
            printf("%-22s 2^%d %6" PRId64 " %5" PRId64 " %5" PRId64 " %6" PRId64 " %6" PRId64 " %6" PRId64 "\n", names[k], bits, v[0][s], v[1][s],
                   v[2][s], v[3][s], v[4][s], v[5][s]);
        }
        line("r, r: lowest bits", bits, 0, count(LOW, 0, bits, 0));
        line("h, h: highest bits", bits, 1, count(HIGH, 0, bits, 1));
        line("not used: h, h lowest", bits, 0, count(HIGH, 0, bits, 0));
        line("not used: h, r lowest", bits, 0, count(MIXED, 0, bits, 0));
        line("not used: r, r highest", bits, 1, count(LOW, 0, bits, 1));
    }
    return 0;
}
