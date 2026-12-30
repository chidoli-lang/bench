#include "../common/run.h"
#include "table.h"

enum { COUNT = 100000, BATCH = COUNT / 10, FRAMES = 1050 };

struct World {
    struct Table map;
    int32_t *lookup, *live;
    int64_t *turn;
};
struct Results {
    int64_t looked, found, replaced, removed, sum;
};

static void *room(int64_t count, size_t size) {
    void *p = calloc((size_t)count, size);
    if (!p) abort();
    return p;
}

static int32_t key_of(int64_t i) {
    uint32_t x = to_u32(i) * 0x9E3779B1u;
    x ^= x >> 15;
    x *= 0x85EBCA77u;
    x ^= x >> 13;
    return (int32_t)x;
}

static int64_t random_below(int64_t n, int64_t *rng) {
    *rng = add(mul(*rng, 1103515245), 12345) % 2147483647;
    return *rng % n;
}

static void shuffle_keys(int32_t *list, int64_t count, int64_t *rng) {
    for (int64_t s = count - 1; s > 0; s--) {
        int64_t j = at(random_below(add(s, 1), rng), count), k = at(s, count);
        int32_t kept = list[k];
        list[k] = list[j];
        list[j] = kept;
    }
}

static void first_state(struct World *w, int64_t bias) {
    for (int64_t i = 0; i < COUNT; i++) {
        int32_t key = key_of(add(i, bias));
        table_put(&w->map, key, add(add(mul(i, 17) % 1000, 1), bias));
        w->live[at(i, COUNT)] = key;
        w->lookup[at(i, COUNT)] = i % 4 == 0 ? key_of(add(add(COUNT, i), bias)) : key;
    }
    for (int64_t k = 0; k < BATCH; k++) w->turn[at(k, BATCH)] = k;
    int64_t rng = add(123456789, bias);
    shuffle_keys(w->lookup, COUNT, &rng);
    shuffle_keys(w->live, COUNT, &rng);
    for (int64_t s = BATCH - 1; s > 0; s--) {
        int64_t j = at(random_below(add(s, 1), &rng), BATCH), k = at(s, BATCH);
        int64_t kept = w->turn[k];
        w->turn[k] = w->turn[j];
        w->turn[j] = kept;
    }
}

static struct Results step(struct World *w, int64_t n) {
    int64_t offset = mul(n, BATCH) % COUNT;
    struct Results r = {0};
    for (int64_t i = 0; i < COUNT; i++) {
        const int64_t *found = table_find(&w->map, w->lookup[at(i, COUNT)]);
        if (found) r.found = add(r.found, 1);
        r.looked = wrap_add(wrap_mul(r.looked, 31), found ? *found : n);
    }

    for (int64_t k = 0; k < BATCH; k++) {
        int32_t q = w->live[at(add(add(offset, BATCH), k) % COUNT, COUNT)];
        int64_t *value = table_find(&w->map, q);
        if (value) {
            r.replaced = wrap_add(r.replaced, *value);
            *value = wrap_add(wrap_mul(q, 7), add(n, k));
        }
    }

    for (int64_t k = 0; k < BATCH; k++) {
        int64_t value;
        if (table_remove(&w->map, w->live[at(add(offset, k) % COUNT, COUNT)], &value)) r.removed = wrap_add(r.removed, value);
    }

    for (int64_t k = 0; k < BATCH; k++) {
        int32_t q = w->live[at(add(offset, w->turn[at(k, BATCH)]) % COUNT, COUNT)];
        table_put(&w->map, q, wrap_add(r.removed, wrap_add(wrap_mul(q, 3), add(n, k))));
    }

    int64_t delta = add(n % 5, -2);
    for (int64_t row = 0; row < w->map.len; row++) {
        int64_t *value = &w->map.values[at(row, w->map.len)];
        *value = wrap_add(*value, delta);
        r.sum = wrap_add(r.sum, *value);
    }
    return r;
}

static void put_state(const struct World *w) {
    for (int64_t i = 0; i < COUNT; i++) {
        const int64_t *value = table_find(&w->map, w->live[at(i, COUNT)]);
        if (value) bench_put_i64(*value);
    }
}

int main(void) {
    struct World w = {
        .map = table_new(COUNT),
        .lookup = room(COUNT, sizeof *w.lookup),
        .live = room(COUNT, sizeof *w.live),
        .turn = room(BATCH, sizeof *w.turn),
    };
    static struct Results results[FRAMES];
    first_state(&w, bench_bias());
    for (int64_t frame = 0; frame < FRAMES; frame++) {
        bench_start(frame);
        results[at(frame, FRAMES)] = step(&w, frame);
        int32_t due = bench_stop();
        if (due == 0) continue;
        for (int64_t i = frame + 1 - due; i <= frame; i++) {
            const struct Results *r = &results[at(i, FRAMES)];
            bench_put_i64(r->looked);
            bench_put_i64(r->found);
            bench_put_i64(r->replaced);
            bench_put_i64(r->removed);
            bench_put_i64(r->sum);
        }
        put_state(&w);
    }
    bench_finish();
    table_free(&w.map);
    free(w.lookup);
    free(w.live);
    free(w.turn);
}
