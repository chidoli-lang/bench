// Prints workloads/maps_hash_quality.txt: how well the forms of the hash function in
// workloads/maps.md spread the 100,000 keys over places and marks, beside random
// numbers. It counts in whole numbers, so that every compiler gives the same. It
// ends with 1 if a form that is used misses a limit of that page.
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { COUNT = 100000, MISSES = COUNT / 4, SEEDS = 20 };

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

// How a map gets the place. Marks are the highest 7 bits; they are counted only for
// the lowest bits as the place.
enum Way { LOWEST, HIGHEST, REMAINDER };
static int64_t place(uint64_t v, enum Way way, int64_t size) {
    if (way == LOWEST) return (int64_t)(v & (uint64_t)(size - 1));
    if (way == REMAINDER) return (int64_t)(v % (uint64_t)size);
    return (int64_t)(v >> (size == 1 << 17 ? 47 : 46));
}

static struct Numbers count(enum Form f, uint64_t seed, enum Way way, int64_t size, int64_t group) {
    static uint64_t all[COUNT + MISSES], slot[1 << 18];
    static uint8_t used[1 << 18];
    static int32_t first[1 << 18], after[COUNT];
    int64_t mask = size - 1, marks[128] = {0};
    struct Numbers n = {0};
#define PLACE(v) place(v, way, size)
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
    if (way != LOWEST) return n;
    // A table that looks at a group of 16 or 8 marks at once, from the place on, and
    // goes on by 1, 2, 3 and so on groups until one with a free place: a common way to
    // use marks. With groups of 1 it goes on one by one.
    memset(used, 0, sizeof used);
    for (int64_t i = 0; i < COUNT; i++) {
        int64_t p = PLACE(all[i]), by = 0, at = -1;
        while (at < 0) {
            for (int64_t k = 0; k < group && at < 0; k++) {
                if (!used[(p + k) & mask]) at = (p + k) & mask;
            }
            by = group == 1 ? 1 : by + group;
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
            for (int64_t k = 0; k < group; k++) {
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
            by = group == 1 ? 1 : by + group;
            p += by;
        }
    }
    return n;
}

enum { PLACES, LEAST, MOST, PLACE_RATE, MISSING_RATE, FALSE_RATE, FIGURES };

// 128 * part / whole in millionths: 1000000 means one in 128, as with random marks.
static int64_t rate(int64_t part, int64_t whole) { return whole ? (part * 128000000 + whole / 2) / whole : 0; }

static void figures(struct Numbers n, int64_t *f) {
    f[PLACES] = n.places;
    f[LEAST] = n.least;
    f[MOST] = n.most;
    f[PLACE_RATE] = rate(n.same, n.pairs);
    f[MISSING_RATE] = rate(n.msame, n.mpairs);
    f[FALSE_RATE] = rate(n.false_marks, n.seen);
}

// `twice` holds two times each figure, so that a median of 20 stays whole.
static void line(const char *name, int marks, const int64_t *twice) {
    printf("  %-22s", name);
    for (int i = 0; i < FIGURES; i++) {
        if (i > 0 && !marks) printf("        -");
        else if (i < PLACE_RATE) printf(" %6" PRId64 ".%d", twice[i] / 2, twice[i] % 2 ? 5 : 0);
        else printf(" %8" PRId64, (twice[i] + 10000) / 20000); // hundredths
    }
}

static int by_size(const void *a, const void *b) {
    int64_t x = *(const int64_t *)a, y = *(const int64_t *)b;
    return (x > y) - (x < y);
}

// The limits: at least 99% of the places, no mark rarer than 0.9 or commoner than 1.1
// times, no rate above 1.25 times the median of random numbers.
static int good(int marks, const int64_t *f, const int64_t *median) {
    if (f[PLACES] * 100 < median[PLACES] * 99) return 0;
    if (!marks) return 1;
    if (f[LEAST] * 10 < median[LEAST] * 9 || f[MOST] * 10 > median[MOST] * 11) return 0;
    for (int i = PLACE_RATE; i < FIGURES; i++) {
        if (f[i] * 4 > median[i] * 5) return 0;
    }
    return 1;
}

// How often two keys of the map have the same hash value, and a missing key and one of
// the map; `mask` says which bits count. A map that keeps the whole value
// (libc++) compares such keys in vain if they meet.
static int by_value(const void *a, const void *b) {
    uint64_t x = *(const uint64_t *)a, y = *(const uint64_t *)b;
    return (x > y) - (x < y);
}
static void same_values(enum Form f, uint64_t seed, uint64_t mask, int64_t *pairs, int64_t *missing) {
    static uint64_t v[COUNT];
    for (uint32_t i = 0; i < COUNT; i++) v[i] = hash(f, seed, key_of(i)) & mask;
    qsort(v, COUNT, sizeof *v, by_value);
    *pairs = *missing = 0;
    for (int64_t i = 0; i < COUNT; i++) {
        for (int64_t j = i + 1; j < COUNT && v[j] == v[i]; j++) ++*pairs;
    }
    for (uint32_t i = 0; i < MISSES; i++) {
        uint64_t w = hash(f, seed, key_of(COUNT + 4 * i)) & mask;
        int64_t low = 0, high = COUNT;
        while (low < high) {
            int64_t mid = (low + high) / 2;
            if (v[mid] < w) low = mid + 1;
            else high = mid;
        }
        for (; low < COUNT && v[low] == w; low++) ++*missing;
    }
}

int main(void) {
    static const struct { const char *name; enum Way way; int64_t size, group; } ways[] = {
        {"lowest 17 bits, 16 marks at once", LOWEST, 1 << 17, 16},
        {"lowest 17 bits, 8 marks at once", LOWEST, 1 << 17, 8},
        {"lowest 17 bits, one mark after the other", LOWEST, 1 << 17, 1},
        {"lowest 18 bits, 16 marks at once", LOWEST, 1 << 18, 16},
        {"highest 17 bits", HIGHEST, 1 << 17, 0},
        {"highest 18 bits", HIGHEST, 1 << 18, 0},
        {"remainder by 107897", REMAINDER, 107897, 0},
        {"remainder by 100003", REMAINDER, 100003, 0},
    };
    static const struct { const char *name; enum Form form; } forms[] = {{"r, r", LOW}, {"h, h", HIGH}, {"h, r", MIXED}};
    int bad = 0;
    printf("  form                     places   rarest  commonest  place  missing    false\n");
    for (size_t w = 0; w < sizeof ways / sizeof *ways; w++) {
        enum Way way = ways[w].way;
        int marks = way == LOWEST;
        int64_t v[FIGURES][SEEDS], least[FIGURES], median[FIGURES], most[FIGURES];
        for (int s = 0; s < SEEDS; s++) {
            int64_t f[FIGURES];
            figures(count(RANDOM, (uint64_t)s, way, ways[w].size, ways[w].group), f);
            for (int i = 0; i < FIGURES; i++) v[i][s] = f[i];
        }
        for (int i = 0; i < FIGURES; i++) {
            qsort(v[i], SEEDS, sizeof v[i][0], by_size);
            least[i] = 2 * v[i][0];
            median[i] = v[i][SEEDS / 2 - 1] + v[i][SEEDS / 2];
            most[i] = 2 * v[i][SEEDS - 1];
        }
        printf("place: %s\n", ways[w].name);
        line("random, least of 20", marks, least);
        printf("\n");
        line("random, median", marks, median);
        printf("\n");
        line("random, most of 20", marks, most);
        printf("\n");
        for (size_t k = 0; k < sizeof forms / sizeof *forms; k++) {
            int64_t f[FIGURES];
            figures(count(forms[k].form, 0, way, ways[w].size, ways[w].group), f);
            for (int i = 0; i < FIGURES; i++) f[i] *= 2;
            line(forms[k].name, marks, f);
            // The form that workloads/maps.md gives to a map of this kind.
            int used = forms[k].form == (way == HIGHEST ? HIGH : LOW), ok = good(marks, f, median);
            if (used && !ok) bad = 1;
            printf("  %s, %s\n", used ? "used" : "not used", ok ? "within the limits" : "misses a limit");
        }
    }
    printf("the same whole hash value: two keys of the map; a missing key and one of the map\n");
    int64_t most[2][2] = {{0}}, all[2][2] = {{0}}, n[2];
    for (int half = 0; half < 2; half++) {
        for (int s = 0; s < SEEDS; s++) {
            same_values(RANDOM, (uint64_t)s, half ? UINT32_MAX : UINT64_MAX, &n[0], &n[1]);
            for (int i = 0; i < 2; i++) {
                all[half][i] += n[i];
                if (n[i] > most[half][i]) most[half][i] = n[i];
            }
        }
        printf("  random, %d bits: 20 times together %" PRId64 "; %" PRId64 ", most %" PRId64 "; %" PRId64 "\n", half ? 32 : 64, all[half][0], all[half][1], most[half][0], most[half][1]);
    }
    same_values(LOW, 0, UINT64_MAX, &n[0], &n[1]);
    printf("  r, r: %" PRId64 "; %" PRId64 "\n", n[0], n[1]);
    return bad;
}
