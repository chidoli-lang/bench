// Eight f32 at once for C and C++. Neither has SIMD types in its stable standard, so these
// are the vector types of GCC and Clang, which both compilers have for every processor.
#ifndef LANES_H
#define LANES_H
#include "../common/checks.h"
#include <string.h>

enum { LANES = 8 };
typedef float f32x8 __attribute__((vector_size(32)));
typedef int32_t mask8 __attribute__((vector_size(32))); // each lane 0 or -1

static inline f32x8 filled(float x) {
    f32x8 v = {x, x, x, x, x, x, x, x};
    return v;
}
// Eight elements from i on, of an array with n elements. With checks all must be inside.
static inline f32x8 load8(const float *p, int64_t i, int64_t n) {
    f32x8 v;
    memcpy(&v, p + at_lanes(i, LANES, n), sizeof v);
    return v;
}
static inline void store8(float *p, int64_t i, int64_t n, f32x8 v) { memcpy(p + at_lanes(i, LANES, n), &v, sizeof v); }
// The lanes of a where the mask is set, and those of b elsewhere.
static inline f32x8 select8(mask8 m, f32x8 a, f32x8 b) { return (f32x8)((m & (mask8)a) | (~m & (mask8)b)); }
#endif
