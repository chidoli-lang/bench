#include "reference.h"

enum { COUNT = 100000, BATCH = COUNT / 10 };

// value[i] belongs to key_of(i + bias). Different i have different keys, so no map is
// needed. live and lookup hold such i; a lookup of an i from COUNT on finds nothing.
static int64_t value[COUNT];
static int there[COUNT];
static int64_t bias;
static int64_t live[COUNT], lookup[COUNT], turn[BATCH];

static int32_t key_of(int64_t i) {
    uint32_t x = (uint32_t)(i + bias) * UINT32_C(0x9E3779B1);
    x ^= x >> 15;
    x *= UINT32_C(0x85EBCA77);
    x ^= x >> 13;
    int32_t k;
    memcpy(&k, &x, 4);
    return k;
}
static int64_t wrap(uint64_t v) {
    int64_t r;
    memcpy(&r, &v, 8);
    return r;
}

static void shuffle(int64_t *a, int64_t count, int64_t *rng) {
    for (int64_t s = count - 1; s > 0; s--) {
        *rng = (*rng * 1103515245 + 12345) % 2147483647;
        int64_t j = *rng % (s + 1), kept = a[s];
        a[s] = a[j];
        a[j] = kept;
    }
}

static void setup(void) {
    bias = bench_bias();
    if (bias < 0 || bias > UINT32_MAX - (2 * COUNT - 4)) exit(1); // the last i + bias must be a u32
    for (int64_t i = 0; i < COUNT; i++) {
        value[i] = i * 17 % 1000 + 1 + bias;
        there[i] = 1;
        live[i] = i;
        lookup[i] = i % 4 == 0 ? COUNT + i : i;
    }
    int64_t rng = 123456789 + bias;
    shuffle(lookup, COUNT, &rng);
    shuffle(live, COUNT, &rng);
    for (int64_t k = 0; k < BATCH; k++) turn[k] = k;
    shuffle(turn, BATCH, &rng);
}

static void frame(int64_t number) {
    int64_t offset = number * BATCH % COUNT, delta = number % 5 - 2, found = 0;
    uint64_t looked = 0, replaced = 0, removed = 0, sum = 0;
    for (int64_t n = 0; n < COUNT; n++) {
        int64_t i = lookup[n];
        int hit = i < COUNT && there[i];
        int64_t v = hit ? value[i] : number;
        put_item(hit);
        put_item(v);
        looked = looked * 31 + (uint64_t)v;
        found += hit;
    }
    for (int64_t k = 0; k < BATCH; k++) {
        int64_t i = live[(offset + BATCH + k) % COUNT];
        if (!there[i]) exit(1);
        replaced += (uint64_t)value[i];
        value[i] = wrap((uint64_t)(int64_t)key_of(i) * 7 + (uint64_t)(number + k));
    }
    for (int64_t k = 0; k < BATCH; k++) {
        int64_t i = live[(offset + k) % COUNT];
        if (!there[i]) exit(1);
        there[i] = 0;
        removed += (uint64_t)value[i];
    }
    for (int64_t k = 0; k < BATCH; k++) {
        int64_t i = live[(offset + turn[k]) % COUNT];
        if (there[i]) exit(1);
        there[i] = 1;
        value[i] = wrap(removed + (uint64_t)(int64_t)key_of(i) * 3 + (uint64_t)(number + k));
    }
    for (int64_t i = 0; i < COUNT; i++) {
        value[i] = wrap((uint64_t)value[i] + (uint64_t)delta);
        sum += (uint64_t)value[i];
    }
    put_u64(looked);
    put_i64(found);
    put_u64(replaced);
    put_u64(removed);
    put_u64(sum);
}

static void state(void) {
    for (int64_t n = 0; n < COUNT; n++) put_i64(value[live[n]]);
}
