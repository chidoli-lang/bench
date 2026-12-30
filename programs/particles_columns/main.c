#include "../common/checks.h"
#include "../common/run.h"

enum { COUNT = 1000000, FRAMES = 1050 };
static const float DT = 0.016f;

struct Particles {
    int64_t count;
    float *px, *py, *vx, *vy, *mass;
    uint8_t *kind;
    int64_t *tag;
};

static void *room(int64_t count, size_t size) {
    void *p = calloc((size_t)count, size);
    if (!p) abort();
    return p;
}

static struct Particles first_state(int64_t count, int64_t bias) {
    struct Particles ps = {
        .count = count,
        .px = room(count, sizeof(float)),
        .py = room(count, sizeof(float)),
        .vx = room(count, sizeof(float)),
        .vy = room(count, sizeof(float)),
        .mass = room(count, sizeof(float)),
        .kind = room(count, sizeof(uint8_t)),
        .tag = room(count, sizeof(int64_t)),
    };
    for (int64_t i = 0; i < count; i++) {
        int64_t k = at(i, count);
        ps.px[k] = (float)add(i, bias) * 0.25f;
        ps.py[k] = (float)add(i, bias) * 0.125f;
        ps.vx[k] = (float)add(i % 1024, bias) * 0.5f + 0.1f;
        ps.vy[k] = (float)add(i % 512, bias) * 0.25f + 1.0f;
        ps.mass[k] = 1.0f;
        ps.kind[k] = (uint8_t)(i % 4);
        ps.tag[k] = i;
    }
    return ps;
}

static void step(struct Particles *ps) {
    int64_t count = ps->count;
    float *restrict px = ps->px, *restrict py = ps->py;
    const float *restrict vx = ps->vx, *restrict vy = ps->vy;
    for (int64_t i = 0; i < count; i++) {
        int64_t k = at(i, count);
        px[k] += vx[k] * DT;
        py[k] += vy[k] * DT;
    }
}

static void put_state(const struct Particles *ps) {
    for (int64_t i = 0; i < ps->count; i++) {
        int64_t k = at(i, ps->count);
        bench_put_f32(ps->px[k]);
        bench_put_f32(ps->py[k]);
        bench_put_f32(ps->vx[k]);
        bench_put_f32(ps->vy[k]);
        bench_put_f32(ps->mass[k]);
        bench_put_i64(ps->kind[k]);
        bench_put_i64(ps->tag[k]);
    }
}

int main(void) {
    struct Particles ps = first_state(COUNT, bench_bias());
    for (int64_t frame = 0; frame < FRAMES; frame++) {
        int64_t start = bench_clock();
        step(&ps);
        int64_t end = bench_clock();
        if (bench_frame(frame, end - start)) put_state(&ps);
    }
    bench_end();
    free(ps.px);
    free(ps.py);
    free(ps.vx);
    free(ps.vy);
    free(ps.mass);
    free(ps.kind);
    free(ps.tag);
}
