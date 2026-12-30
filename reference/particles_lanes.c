#include "reference.h"

enum { COUNT = 500003 };
static float x[COUNT], y[COUNT], vx[COUNT], vy[COUNT];
static const struct { float x, y, r; } posts[2] = {{4.0f, 2.0f, 3.0f}, {12.0f, 6.0f, 4.0f}};

static void setup(void) {
    for (int64_t i = 0; i < COUNT; i++) {
        x[i] = (float)(i % 16);
        y[i] = (float)(i % 16) * 0.5f;
        vx[i] = (float)(i % 7 + 1) * 0.5f;
        vy[i] = (float)(i % 5 + 1) * 0.25f;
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
