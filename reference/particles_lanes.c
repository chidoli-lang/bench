#include "reference.h"

enum { COUNT = 500003 };
static float x[COUNT], y[COUNT], vx[COUNT], vy[COUNT];
static const struct { float x, y, r; } posts[2] = {{4.0f, 2.0f, 3.0f}, {12.0f, 6.0f, 4.0f}};

static int64_t rng;
// From 0 to below n / 1024, in steps of 1 / 1024.
static float draw(int64_t n) {
    rng = (rng * 1103515245 + 12345) % 2147483647;
    return (float)(rng % n) * 0.0009765625f;
}

static void setup(void) {
    rng = 246813579 + bench_bias();
    for (int64_t i = 0; i < COUNT; i++) {
        x[i] = draw(16384);
        y[i] = draw(8192);
        vx[i] = draw(4096) + 0.25f;
        vy[i] = draw(1024) + 0.25f;
    }
}

static void frame(int64_t number) {
    (void)number;
    for (int64_t i = 0; i < COUNT; i++) {
        x[i] = x[i] + vx[i] * 0.016f;
        y[i] = y[i] + vy[i] * 0.016f;
        int hit = 0;
        for (int p = 0; p < 2; p++) {
            float dx = x[i] - posts[p].x, dy = y[i] - posts[p].y;
            if (dx * dx + dy * dy < posts[p].r * posts[p].r) hit = 1;
        }
        if (hit) {
            vx[i] = -vx[i];
            vy[i] = -vy[i];
        }
    }
}

static void state(void) {
    for (int64_t i = 0; i < COUNT; i++) {
        put_f32(x[i]);
        put_f32(y[i]);
        put_f32(vx[i]);
        put_f32(vy[i]);
    }
}
