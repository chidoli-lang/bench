#include "../common/run.h"
#include "lanes.h"
#include <stdbool.h>

enum { COUNT = 500003, FRAMES = 1050, POSTS = 2 };
static const float DT = 0.016f;

struct Particles {
    int64_t count;
    float *x, *y, *vx, *vy;
};
struct Post {
    float x, y, r;
};
static const struct Post posts[POSTS] = {{4, 2, 3}, {12, 6, 4}};

static float *room(int64_t count) {
    float *p = calloc((size_t)count, sizeof *p);
    if (!p) abort();
    return p;
}

static float draw(int64_t *rng, int64_t m) {
    *rng = add(mul(*rng, 1103515245), 12345) % 2147483647;
    return (float)(*rng % m) * 0.0009765625f;
}

static struct Particles first_state(int64_t count, int64_t bias) {
    struct Particles ps = {.count = count, .x = room(count), .y = room(count), .vx = room(count), .vy = room(count)};
    int64_t rng = add(246813579, bias);
    for (int64_t i = 0; i < count; i++) {
        int64_t k = at(i, count);
        ps.x[k] = draw(&rng, 16384);
        ps.y[k] = draw(&rng, 8192);
        ps.vx[k] = draw(&rng, 4096) + 0.25f;
        ps.vy[k] = draw(&rng, 1024) + 0.25f;
    }
    return ps;
}

static inline bool touches(struct Post post, float x, float y) {
    float dx = x - post.x, dy = y - post.y;
    return dx * dx + dy * dy < post.r * post.r;
}

static inline mask8 touches8(struct Post post, f32x8 x, f32x8 y) {
    f32x8 dx = x - filled(post.x), dy = y - filled(post.y);
    return dx * dx + dy * dy < filled(post.r * post.r);
}

static void step(struct Particles *ps) {
    int64_t n = ps->count, i = 0;
    float *restrict xs = ps->x, *restrict ys = ps->y, *restrict vxs = ps->vx, *restrict vys = ps->vy;
    for (; i <= n - LANES; i += LANES) {
        f32x8 vx = load8(vxs, i, n), vy = load8(vys, i, n);
        f32x8 x = load8(xs, i, n) + vx * filled(DT), y = load8(ys, i, n) + vy * filled(DT);
        mask8 hit = {0};
        for (int p = 0; p < POSTS; p++) hit |= touches8(posts[at(p, POSTS)], x, y);
        store8(xs, i, n, x);
        store8(ys, i, n, y);
        store8(vxs, i, n, select8(hit, -vx, vx));
        store8(vys, i, n, select8(hit, -vy, vy));
    }
    for (; i < n; i++) {
        int64_t k = at(i, n);
        xs[k] += vxs[k] * DT;
        ys[k] += vys[k] * DT;
        bool hit = false;
        for (int p = 0; p < POSTS; p++) hit |= touches(posts[at(p, POSTS)], xs[k], ys[k]);
        if (hit) {
            vxs[k] = -vxs[k];
            vys[k] = -vys[k];
        }
    }
}

static void put_state(const struct Particles *ps) {
    for (int64_t i = 0; i < ps->count; i++) {
        int64_t k = at(i, ps->count);
        bench_put_f32(ps->x[k]);
        bench_put_f32(ps->y[k]);
        bench_put_f32(ps->vx[k]);
        bench_put_f32(ps->vy[k]);
    }
}

int main(void) {
    struct Particles ps = first_state(COUNT, bench_bias());
    for (int64_t frame = 0; frame < FRAMES; frame++) {
        bench_start(frame);
        step(&ps);
        if (bench_stop()) put_state(&ps);
    }
    bench_finish();
    free(ps.x);
    free(ps.y);
    free(ps.vx);
    free(ps.vy);
}
