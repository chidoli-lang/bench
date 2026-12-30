#include "reference.h"

enum { COUNT = 1000000 };
struct Particle { float px, py, vx, vy, mass; uint8_t kind; int64_t tag; };
static struct Particle ps[COUNT];

static void setup(void) {
    int64_t bias = bench_bias();
    for (int64_t i = 0; i < COUNT; i++) {
        ps[i] = (struct Particle){
            (float)(i + bias) * 0.25f, (float)(i + bias) * 0.125f,
            (float)(i % 1024 + bias) * 0.5f + 0.1f, (float)(i % 512 + bias) * 0.25f + 1.0f,
            1.0f, (uint8_t)(i % 4), i,
        };
    }
}

static void frame(int64_t number) {
    (void)number;
    for (int64_t i = 0; i < COUNT; i++) {
        ps[i].px = ps[i].px + ps[i].vx * 0.016f;
        ps[i].py = ps[i].py + ps[i].vy * 0.016f;
    }
}

static void state(void) {
    for (int64_t i = 0; i < COUNT; i++) {
        put_f32(ps[i].px);
        put_f32(ps[i].py);
        put_f32(ps[i].vx);
        put_f32(ps[i].vy);
        put_f32(ps[i].mass);
        put_i64(ps[i].kind);
        put_i64(ps[i].tag);
    }
}
