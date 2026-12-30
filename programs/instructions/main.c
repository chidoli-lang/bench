// See programs/instructions.sh. The same in each language.
#include "../common/guarantee.h"
#include "../particles_lanes/lanes.h"
#include <stdint.h>

enum { COUNT = 1000 };

// Each has code of its own, which programs/instructions.sh reads.
#define PROBE static __attribute__((noinline))

PROBE void advance(float *restrict x, const float *restrict v, int64_t n) {
    for (int64_t i = 0; i < n; i++) x[at(i, n)] += v[at(i, n)] * 0.25f;
}
PROBE void back(float *restrict x, const float *restrict v, int64_t n) {
    for (int64_t i = 0; i <= n - LANES; i += LANES) store8(x, i, n, load8(x, i, n) - load8(v, i, n));
}
PROBE void larger(uint32_t *restrict p, const uint32_t *restrict q, int64_t n) {
    for (int64_t i = 0; i < n; i++) p[at(i, n)] = p[at(i, n)] > q[at(i, n)] ? p[at(i, n)] : q[at(i, n)];
}
PROBE void mix(uint32_t *restrict p, const uint32_t *restrict q, const uint32_t *restrict r, int64_t n) {
    for (int64_t i = 0; i < n; i++) p[at(i, n)] = p[at(i, n)] ^ q[at(i, n)] ^ r[at(i, n)];
}
PROBE uint64_t chain(const uint64_t *y, int64_t n, uint64_t h) {
    for (int64_t i = 0; i < n; i++) h = (h >> (y[at(i, n)] & 63)) ^ (y[at(i, n)] & ~h);
    return h;
}

int main(void) {
    static float x[COUNT], v[COUNT];
    static uint32_t p[COUNT], q[COUNT], r[COUNT];
    static uint64_t y[COUNT];
    int64_t from = guarantee_value();
    for (int64_t i = 0; i < COUNT; i++) {
        x[i] = (float)(i + from), v[i] = (float)(i % 7);
        p[i] = (uint32_t)((i * 37 + from) % 1000), q[i] = (uint32_t)(i * 91 % 1000), r[i] = (uint32_t)(i + from);
        y[i] = (uint64_t)(i + from) * 1234567890123;
    }
    int64_t n = at(guarantee_case(), COUNT + 1);
    advance(x, v, n);
    back(x, v, n);
    larger(p, q, n);
    int64_t sum = 0;
    for (int64_t i = 0; i < COUNT; i++) sum += (int64_t)(x[i] * 4) + p[i];
    guarantee_answer(sum);
    mix(p, q, r, n);
    sum = 0;
    for (int64_t i = 0; i < COUNT; i++) sum += p[i];
    guarantee_answer(sum);
    guarantee_answer((int64_t)(chain(y, n, 1) >> 1));
}
