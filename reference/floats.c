// Makes workloads/floats.txt, the inputs of rule 9 of METHOD.md: for each way in which a
// program could compute otherwise, values whose result it would change. The file has the
// right results too, so the test of the programs needs nothing from here.
// The search is the same on every machine: it uses only operations that IEEE 754 fixes.
#ifdef __clang__ // GCC does not know it and has -frounding-math, see reference/build.sh.
#pragma STDC FENV_ACCESS ON
#endif
#include <fenv.h>
#include <float.h>
#include <inttypes.h>
#include <math.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// So that no compiler computes with another rounding mode than the one set, or joins anything.
typedef volatile float F;
typedef volatile double D;
static const float DT = 0.016f;

static uint64_t rng = 88172645463325252u;
static uint64_t next(void) {
    rng ^= rng << 13, rng ^= rng >> 7, rng ^= rng << 17;
    return rng;
}
static uint32_t bits(float v) {
    uint32_t b;
    memcpy(&b, &v, 4);
    return b;
}
static uint64_t bits_64(double v) {
    uint64_t b;
    memcpy(&b, &v, 8);
    return b;
}
static void fail(const char *what, const char *name) {
    fprintf(stderr, "%s: %s\n", what, name);
    exit(1);
}
// 24 random bits with an exponent from low to high and a random sign.
static float number(int low, int high) {
    float m = (float)(8388608 + next() % 8388608) * 0x1p-23f;
    bool minus = next() % 2 == 0;
    int power = low + (int)(next() % (uint64_t)(high - low + 1));
    return ldexpf(minus ? -m : m, power);
}
static float no_small(float v) { return v != 0 && fabsf(v) < FLT_MIN ? copysignf(0, v) : v; }

// Rounding modes come last: the way is then the right one with this mode.
enum { UP = 100, DOWN, ZERO };
static int mode(int way) { return way == UP ? FE_UPWARD : way == DOWN ? FE_DOWNWARD : way == ZERO ? FE_TOWARDZERO : FE_TONEAREST; }

static void set_rounding(int to) {
    if (fesetround(to) || fegetround() != to) fail("no such rounding mode", "fesetround");
}
// The nearest f32 of an exact number, but of two that are as near the one farther from 0.
static float away(double exact) {
    float near = (float)exact, other = nextafterf(near, (double)near < exact ? INFINITY : -INFINITY);
    if ((double)near == exact || fabs(exact - (double)near) != fabs((double)other - exact)) return near;
    return fabsf(other) > fabsf(near) ? other : near;
}
static bool exact_sum(double a, double b) {
    D s = a + b, back = s - a, left = s - back;
    return back == b && left == a;
}

// x + (v * 0.016)
enum { RIGHT, JOINED, WIDE, WIDE_CONSTANT, DIVIDED, SMALL_IN, SMALL_OUT, SKIPPED, SIGN_LOST, AWAY_PRODUCT, AWAY_SUM };
static float move(int way, float x, float v) {
    F a = x, b = v, c = DT, r;
    D wide = v;
    switch (way) {
    case JOINED: return fmaf(v, DT, x);
    case WIDE: wide = wide * (double)DT, wide = wide + (double)x; return (float)wide;
    case WIDE_CONSTANT: wide = wide * 0.016, r = (float)wide; return a + r;
    case DIVIDED: c = 62.5f, r = b / c; return a + r;
    case SMALL_IN: a = no_small(x), b = no_small(v), r = b * c, r = no_small(r); return a + r;
    case SMALL_OUT: r = b * c, r = no_small(r), r = a + r; return no_small(r);
    case SKIPPED: return v == 0 ? x : move(RIGHT, x, v);
    case AWAY_PRODUCT: r = away((double)v * (double)DT); return a + r;
    case AWAY_SUM: r = b * c; return exact_sum((double)x, (double)r) ? away((double)x + (double)r) : a + r;
    case SIGN_LOST: r = move(RIGHT, x, v); return r == 0 ? 0 : r;
    }
    set_rounding(mode(way));
    r = b * c, r = a + r;
    set_rounding(FE_TONEAREST);
    return r;
}
// (dx * dx) + (dy * dy) < r * r, with dx = x - post.x and dy = y - post.y
struct Post { float x, y, r; };
static const struct Post posts[2] = {{4, 2, 3}, {12, 6, 4}};
enum { JOINED_FIRST = 1, JOINED_SECOND, WIDE_ALL, WIDE_SQUARES, MOVED_SECOND, MOVED_FIRST, OPENED_X, OPENED_Y, OPENED_BOTH, OR_EQUAL };
// x * x - 2 * x * p + p * p
static float opened(float x, float p) {
    F a = x, b = p, s = a * a, t = 2 * b;
    t = t * a, s = s - t, t = b * b;
    return s + t;
}
static bool touches(int way, struct Post p, float x, float y) {
    F a = x, b = y, px = p.x, py = p.y, rr = p.r * p.r, dx, dy, s, t;
    D wx = x, wy = y;
    set_rounding(mode(way));
    dx = a - px, dy = b - py;
    s = dx * dx, t = dy * dy;
    bool usual;
    F sum = s + t;
    usual = sum < rr;
    set_rounding(FE_TONEAREST);
    switch (way) {
    case JOINED_FIRST: return fmaf(dx, dx, t) < rr;
    case JOINED_SECOND: return fmaf(dy, dy, s) < rr;
    case WIDE_ALL: wx = wx - p.x, wy = wy - p.y; return wx * wx + wy * wy < rr;
    case WIDE_SQUARES: wx = dx, wy = dy; return wx * wx + wy * wy < rr;
    case MOVED_SECOND: t = rr - t; return s < t;
    case MOVED_FIRST: s = rr - s; return t < s;
    case OPENED_X: s = opened(x, p.x), sum = s + t; return sum < rr;
    case OPENED_Y: t = opened(y, p.y), sum = s + t; return sum < rr;
    case OPENED_BOTH: s = opened(x, p.x), t = opened(y, p.y), sum = s + t; return sum < rr;
    case OR_EQUAL: return sum <= rr;
    }
    return usual;
}
static bool hit(int way, float x, float y) { return touches(way, posts[0], x, y) || touches(way, posts[1], x, y); }

static int particles;
static void particle(const char *name, float x, float y, float vx, float vy) {
    float x2 = move(RIGHT, x, vx), y2 = move(RIGHT, y, vy);
    // The same in another way: a product of two f32 fits into an f64, and a sum of two f32
    // that is rounded to f64 first is rounded to the same f32.
    if (bits(x2) != bits((float)((double)x + (double)(float)((double)vx * (double)DT)))) fail("two ways to compute differ", name);
    printf("particle %s %08" PRIx32 " %08" PRIx32 " %08" PRIx32 " %08" PRIx32 " %08" PRIx32 " %08" PRIx32 " %d\n", name, bits(x), bits(y), bits(vx), bits(vy), bits(x2), bits(y2), hit(RIGHT, x2, y2));
    particles++;
}
static void moves(const char *name, int way, float x, float v) {
    if (bits(move(way, x, v)) == bits(move(RIGHT, x, v))) fail("changes nothing", name);
    particle(name, x, x, v, v);
}
static void find_move(const char *name, int way) {
    for (int sign = 0; sign < 2; sign++) {
        for (;;) {
            float x = number(-4, 6), v = number(-2, 12);
            if ((x < 0) != sign || bits(move(way, x, v)) == bits(move(RIGHT, x, v))) continue;
            moves(name, way, x, v);
            break;
        }
    }
}
// A particle that does not move, at the edge of one post and not at the other. Its velocity
// is +0 and becomes -0 if it touches.
static void find_touch(const char *name, int way) {
    for (int p = 0; p < 2; p++) {
        int found = 0;
        for (int want = 0; want < 2; want++) {
            for (int tries = 0; tries < 300000; tries++) {
                double r = posts[p].r, dy = (double)number(-6, 1);
                if (dy * dy >= r * r) continue;
                double dx = sqrt(r * r - dy * dy);
                float y = (float)(posts[p].y + dy), x = (float)(posts[p].x + (next() % 2 ? dx : -dx));
                for (int64_t n = (int64_t)(next() % 5) - 2; n != 0; n += n < 0 ? 1 : -1) x = nextafterf(x, n < 0 ? -100 : 100);
                if (way == OR_EQUAL) x = posts[p].x + posts[p].r, y = posts[p].y;
                if (touches(RIGHT, posts[p], x, y) != want || touches(way, posts[p], x, y) == want || touches(RIGHT, posts[1 - p], x, y) || touches(way, posts[1 - p], x, y)) continue;
                particle(name, x, y, 0, 0);
                found++;
                break;
            }
        }
        if (!found) fail("nothing found", name);
    }
}

// A particle that comes to the edge of a post in this frame. Another order of the operations,
// dx = (x - post.x) + (v * 0.016), gives another answer, although the new place is right.
static bool early(struct Post p, float x, float y, float vx, float vy) {
    F ax = x, ay = y, sx = vx, sy = vy, c = DT, dx = ax - p.x, dy = ay - p.y, rr = p.r * p.r;
    sx = sx * c, sy = sy * c, dx = dx + sx, dy = dy + sy;
    dx = dx * dx, dy = dy * dy, dx = dx + dy;
    return dx < rr;
}
static void find_early(const char *name, bool along_x) {
    for (int p = 0; p < 2; p++) {
        for (int want = 0; want < 2; want++) {
            for (int tries = 0;; tries++) {
                if (tries == 10000000) fail("nothing found", name);
                double r = posts[p].r, other = (double)number(-6, 0), edge = sqrt(r * r - other * other);
                float v = number(-4, 4);
                if (next() % 2) edge = -edge;
                double dx = along_x ? edge : other, dy = along_x ? other : edge;
                float vx = along_x ? v : 0, vy = along_x ? 0 : v;
                float x = (float)(posts[p].x + dx - (double)vx * (double)DT), y = (float)(posts[p].y + dy - (double)vy * (double)DT);
                float x2 = move(RIGHT, x, vx), y2 = move(RIGHT, y, vy);
                if (touches(RIGHT, posts[p], x2, y2) != want || early(posts[p], x, y, vx, vy) == want || touches(RIGHT, posts[1 - p], x2, y2) || early(posts[1 - p], x, y, vx, vy)) continue;
                particle(name, x, y, vx, vy);
                break;
            }
        }
    }
}

// The sum of f64(x + y) from the first to the last of 40,000, whose values repeat.
enum { TERMS = 40000, PAIRS = 13 };
enum { TURNED = 1, LANES_2, LANES_4, LANES_8, HALVES, WIDE_TERM, APART, NARROW, SMALL, NO_START, AWAY_TERM };
static double sum(int way, const float *x, const float *y) {
    static double terms[TERMS];
    D total = 0, lanes[8] = {0};
    F narrow = 0;
    set_rounding(mode(way));
    for (int i = 0; i < TERMS; i++) {
        F a = x[i % PAIRS], b = y[i % PAIRS], t = a + b;
        D wa = a, wb = b, wt = t;
        if (way == WIDE_TERM) wt = wa + wb;
        if (way == AWAY_TERM && exact_sum((double)a, (double)b)) wt = away((double)a + (double)b);
        if (way == SMALL) wt = no_small(t);
        if (way == APART) total = total + wa, wt = wb;
        if (way == NARROW) narrow = narrow + t;
        terms[i] = wt;
        total = i == 0 && way == NO_START ? wt : total + wt;
    }
    int n = way == LANES_2 || way == HALVES ? 2 : way == LANES_4 ? 4 : way == LANES_8 ? 8 : 0;
    if (n || way == TURNED) total = 0;
    for (int i = 0; i < TERMS && n; i++) {
        int lane = way == HALVES ? i / (TERMS / 2) : i % n;
        lanes[lane] = lanes[lane] + terms[i];
    }
    for (int i = 0; i < n; i++) total = total + lanes[i];
    for (int i = TERMS - 1; i >= 0 && way == TURNED; i--) total = total + terms[i];
    set_rounding(FE_TONEAREST);
    return way == NARROW ? (double)narrow : total;
}
static void put_sum(const char *name, const float *x, const float *y) {
    printf("sum %s %016" PRIx64, name, bits_64(sum(RIGHT, x, y)));
    for (int i = 0; i < PAIRS; i++) printf(" %08" PRIx32 " %08" PRIx32, bits(x[i]), bits(y[i]));
    printf("\n");
}
static void differs(const char *name, int way, const float *x, const float *y) {
    if (bits_64(sum(way, x, y)) == bits_64(sum(RIGHT, x, y))) fail("changes nothing", name);
}

int main(void) {
    printf("# Made by reference/floats.c; workloads/floats.md says what the lines mean.\n");
    find_move("move_joined", JOINED);
    find_move("move_wide", WIDE);
    find_move("move_wide_constant", WIDE_CONSTANT);
    find_move("move_divided", DIVIDED);
    moves("move_away_product", AWAY_PRODUCT, 0, 3);
    moves("move_away_product", AWAY_PRODUCT, 0, -3);
    find_move("move_away_sum", AWAY_SUM);
    find_move("move_up", UP);
    find_move("move_down", DOWN);
    find_move("move_to_zero", ZERO);
    moves("move_small_place", SMALL_IN, 0x1.8p-130f, 0);
    moves("move_small_speed", SMALL_IN, 0, 0x1.8p-128f);
    moves("move_small_product", SMALL_OUT, 0, 0x1.8p-122f);
    moves("move_small_step", SMALL_IN, 0x1p-126f, -0x1.8p-122f);
    moves("move_small_result", SMALL_OUT, 0x1.8p-126f, -0x1.8p-121f);
    moves("move_no_step", SKIPPED, -0.0f, 0);
    moves("move_minus_zero", SIGN_LOST, -0.0f, -0.0f);
    find_early("touch_early_x", true);
    find_early("touch_early_y", false);
    find_touch("touch_joined_first", JOINED_FIRST);
    find_touch("touch_joined_second", JOINED_SECOND);
    find_touch("touch_wide", WIDE_ALL);
    find_touch("touch_wide_squares", WIDE_SQUARES);
    find_touch("touch_second_moved", MOVED_SECOND);
    find_touch("touch_first_moved", MOVED_FIRST);
    find_touch("touch_opened_x", OPENED_X);
    find_touch("touch_opened_y", OPENED_Y);
    find_touch("touch_opened_both", OPENED_BOTH);
    find_touch("touch_or_equal", OR_EQUAL);
    find_touch("touch_up", UP);
    find_touch("touch_down", DOWN);
    find_touch("touch_to_zero", ZERO);
    // These show nothing. Without a factor 2 or 3 in their number, each comes to every place of
    // a SIMD vector and, moved on by 3 from run to run, to every place behind the vectors.
    while (particles % 2 == 0 || particles % 3 == 0) particle("plain", 1, 2, 3, 4);

    float x[PAIRS], y[PAIRS];
    for (int list = 0; list < 2; list++) {
        for (int i = 0; i < PAIRS; i++) x[i] = number(-10, 30), y[i] = ldexpf(number(-3, 3), ilogbf(x[i]));
        static const int ways[] = {TURNED, LANES_2, LANES_4, LANES_8, HALVES, WIDE_TERM, APART, NARROW, AWAY_TERM, UP, DOWN, ZERO};
        for (size_t i = 0; i < sizeof ways / sizeof *ways; i++) differs("sum_mixed", ways[i], x, y);
        put_sum(list ? "sum_mixed_2" : "sum_mixed_1", x, y);
    }
    for (int i = 0; i < PAIRS; i++) x[i] = number(-140, -128), y[i] = i % 2 ? 0 : FLT_MIN, x[i] = i % 2 ? x[i] : -FLT_MIN * 1.5f;
    differs("sum_small", SMALL, x, y);
    put_sum("sum_small", x, y);
    for (int i = 0; i < PAIRS; i++) x[i] = y[i] = -0.0f;
    differs("sum_minus_zero", NO_START, x, y);
    put_sum("sum_minus_zero", x, y);
    if (fflush(stdout) || ferror(stdout)) return 1;
}
