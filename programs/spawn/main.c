#include "../common/run.h"
#include "pool.h"

enum { COUNT = 160000, BATCH = COUNT / 4, FRAMES = 1050 };
static const float DT = 0.016f;

struct Removed {
    int64_t hp;
    double pos;
};

static void *room(int64_t count, size_t size) {
    void *p = calloc((size_t)count, size);
    if (!p) abort();
    return p;
}

static void shuffle(int64_t *list, int64_t count, int64_t *rng) {
    for (int64_t s = count - 1; s > 0; s--) {
        *rng = add(mul(*rng, 1103515245), 12345) % 2147483647;
        int64_t j = at(*rng % add(s, 1), count), k = at(s, count);
        int64_t kept = list[k];
        list[k] = list[j];
        list[j] = kept;
    }
}

static void first_state(struct Pool *pool, struct Handle *handles, int64_t *order, int64_t *turn, int64_t bias) {
    for (int64_t i = 0; i < COUNT; i++) {
        float f = (float)add(add(mul(i, 13) % 1000, 1), bias) * 0.04f;
        handles[at(i, COUNT)] = pool_insert(pool, (struct Entity){
            .x = f,
            .y = f * 0.5f,
            .vx = (float)add(add(i % 9, -4), bias) * 0.1f,
            .vy = (float)add(add(i % 7, -3), bias) * 0.1f,
            .hp = add(add(i % 50, 10), bias),
        });
        order[at(i, COUNT)] = i;
    }
    for (int64_t k = 0; k < BATCH; k++) turn[at(k, BATCH)] = k;
    int64_t rng = add(987654321, bias);
    shuffle(order, COUNT, &rng);
    shuffle(turn, BATCH, &rng);
}

static struct Removed step(struct Pool *pool, struct Handle *handles, const int64_t *order, const int64_t *turn, int64_t n) {
    int64_t offset = mul(n, BATCH) % COUNT;
    struct Removed removed = {0, 0.0};
    for (int64_t k = 0; k < BATCH; k++) {
        int64_t i = order[at(add(offset, k) % COUNT, COUNT)];
        struct Entity e;
        if (pool_remove(pool, handles[at(i, COUNT)], &e)) {
            removed.hp = add(removed.hp, e.hp);
            removed.pos += (double)(e.x + e.y);
        }
    }

    int64_t base = add(removed.hp % 100, 10);
    for (int64_t k = 0; k < BATCH; k++) {
        int64_t i = order[at(add(offset, turn[at(k, BATCH)]) % COUNT, COUNT)];
        float f = (float)(add(i, n) % 1000) * 0.05f;
        handles[at(i, COUNT)] = pool_insert(pool, (struct Entity){
            .x = f,
            .y = f * 0.5f,
            .vx = 0.25f,
            .vy = -0.125f,
            .hp = add(base, k % 17),
        });
    }

    for (uint32_t place = 0; place < pool->used; place++) {
        struct Entity *e = pool_at(pool, place);
        if (!e) continue;
        e->x += e->vx * DT;
        e->y += e->vy * DT;
        e->hp = add(e->hp, 1);
    }
    return removed;
}

static void put_state(struct Pool *pool, const struct Handle *handles) {
    for (int64_t i = 0; i < COUNT; i++) {
        const struct Entity *e = pool_find(pool, handles[at(i, COUNT)]);
        if (!e) continue;
        bench_put_f32(e->x);
        bench_put_f32(e->y);
        bench_put_f32(e->vx);
        bench_put_f32(e->vy);
        bench_put_i64(e->hp);
    }
}

int main(void) {
    struct Pool pool = pool_new(COUNT);
    struct Handle *handles = room(COUNT, sizeof *handles);
    int64_t *order = room(COUNT, sizeof *order), *turn = room(BATCH, sizeof *turn);
    static struct Removed results[FRAMES];
    first_state(&pool, handles, order, turn, bench_bias());
    for (int64_t frame = 0; frame < FRAMES; frame++) {
        bench_start(frame);
        results[at(frame, FRAMES)] = step(&pool, handles, order, turn, frame);
        int32_t due = bench_stop();
        if (due == 0) continue;
        for (int64_t r = frame + 1 - due; r <= frame; r++) {
            bench_put_i64(results[at(r, FRAMES)].hp);
            bench_put_f64(results[at(r, FRAMES)].pos);
        }
        put_state(&pool, handles);
    }
    bench_finish();
    free(pool.slots);
    free(handles);
    free(order);
    free(turn);
}
