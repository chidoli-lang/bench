// Prints for each frame when it began, by FRAME_CLOCK in nanoseconds, and how
// many nanoseconds it took, and then the checksum. measure/sampler.c writes down the state of the
// processor with the same clock.
#define _POSIX_C_SOURCE 200809L
#define _DARWIN_C_SOURCE
#include "run.h"
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

// On the Mac CLOCK_MONOTONIC counts whole microseconds, and this one steps of about 42 ns.
#ifdef __APPLE__
#define FRAME_CLOCK CLOCK_MONOTONIC_RAW
#else
#define FRAME_CLOCK CLOCK_MONOTONIC
#endif

enum { FRAMES = 1050 };
static int64_t starts[FRAMES], times[FRAMES], frames, start;
static int running, finished;
static uint64_t digest = UINT64_C(14695981039346656037);

static int64_t now(void) {
    struct timespec t;
    int64_t ns;
    if (clock_gettime(FRAME_CLOCK, &t) || __builtin_mul_overflow((int64_t)t.tv_sec, INT64_C(1000000000), &ns) ||
        __builtin_add_overflow(ns, (int64_t)t.tv_nsec, &ns)) {
        abort();
    }
    return ns;
}

void bench_start(int64_t number) {
    if (running || number != frames || frames == FRAMES) abort();
    running = 1;
    start = now();
}

int32_t bench_stop(void) {
    int64_t end = now(), time;
    if (!running || __builtin_sub_overflow(end, start, &time) || time < 0) abort();
    running = 0;
    starts[frames] = start;
    times[frames++] = time;
    return frames == FRAMES ? FRAMES : 0;
}

// Only after the last frame, so that no digest is made in the measured time.
static void put(uint64_t v) {
    if (running || frames != FRAMES || finished) abort();
    digest = (digest ^ v) * UINT64_C(1099511628211);
}
void bench_put_i64(int64_t v) { put((uint64_t)v); }
void bench_put_f32(float v) {
    uint32_t b;
    memcpy(&b, &v, 4);
    put(b);
}
void bench_put_f64(double v) {
    uint64_t b;
    memcpy(&b, &v, 8);
    put(b);
}

void bench_finish(void) {
    if (running || frames != FRAMES || finished) abort();
    finished = 1;
    for (int i = 0; i < FRAMES; i++) printf("%" PRId64 " %" PRId64 "\n", starts[i], times[i]);
    printf("%" PRIu64 "\n", digest);
    if (fflush(stdout) || ferror(stdout)) abort();
}
