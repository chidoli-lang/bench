#include "reference.h"

enum { COUNT = 160000, BATCH = COUNT / 4 };
struct Entity { float x, y, vx, vy; int64_t hp; };

// Place i holds the object that handle i finds, so no pool is needed.
static struct Entity objects[COUNT];
static int64_t order[COUNT], turn[BATCH];

static void shuffle(int64_t *a, int64_t count, int64_t *rng) {
    for (int64_t s = count - 1; s > 0; s--) {
        *rng = (*rng * 1103515245 + 12345) % 2147483647;
        int64_t j = *rng % (s + 1), kept = a[s];
        a[s] = a[j];
        a[j] = kept;
    }
}

static void setup(void) {
    int64_t bias = bench_bias();
    for (int64_t i = 0; i < COUNT; i++) {
        float f = (float)((i * 13) % 1000 + 1 + bias) * 0.04f;
        objects[i] = (struct Entity){f, f * 0.5f, (float)(i % 9 - 4 + bias) * 0.1f, (float)(i % 7 - 3 + bias) * 0.1f, i % 50 + 10 + bias};
        order[i] = i;
    }
    for (int64_t k = 0; k < BATCH; k++) turn[k] = k;
    int64_t rng = 987654321 + bias;
    shuffle(order, COUNT, &rng);
    shuffle(turn, BATCH, &rng);
}

static void frame(int64_t number) {
    int64_t offset = number * BATCH % COUNT, removed_hp = 0;
    double removed_pos = 0.0;
    for (int64_t k = 0; k < BATCH; k++) {
        struct Entity e = objects[order[(offset + k) % COUNT]];
        removed_hp += e.hp;
        removed_pos += (double)(e.x + e.y);
    }
    int64_t base = removed_hp % 100 + 10;
    for (int64_t k = 0; k < BATCH; k++) {
        int64_t i = order[(offset + turn[k]) % COUNT];
        float f = (float)((i + number) % 1000) * 0.05f;
        objects[i] = (struct Entity){f, f * 0.5f, 0.25f, -0.125f, base + k % 17};
    }
    for (int64_t i = 0; i < COUNT; i++) {
        struct Entity *e = &objects[i];
        e->x = e->x + e->vx * 0.016f;
        e->y = e->y + e->vy * 0.016f;
        e->hp += 1;
    }
    put_i64(removed_hp);
    put_f64(removed_pos);
}

static void state(void) {
    for (int64_t i = 0; i < COUNT; i++) {
        put_f32(objects[i].x);
        put_f32(objects[i].y);
        put_f32(objects[i].vx);
        put_f32(objects[i].vy);
        put_i64(objects[i].hp);
    }
}
