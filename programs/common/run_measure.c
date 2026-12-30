// Prints the nanoseconds of each frame and then the checksum.
#define _POSIX_C_SOURCE 200809L
#include "run.h"
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

enum { FRAMES = 1050 };
static int64_t times[FRAMES], frames;
static uint64_t digest = UINT64_C(14695981039346656037);

int64_t bench_clock(void) {
    struct timespec t;
    if (clock_gettime(CLOCK_MONOTONIC, &t)) abort();
    return (int64_t)t.tv_sec * 1000000000 + t.tv_nsec;
}

int32_t bench_frame(int64_t number, int64_t time) {
    if (number != frames || frames == FRAMES) abort();
    times[frames++] = time;
    return frames == FRAMES;
}

static void put(uint64_t v) { digest = (digest ^ v) * UINT64_C(1099511628211); }
void bench_put_i64(int64_t v) { put((uint64_t)v); }
void bench_put_f32(float v) {
    uint32_t b;
    memcpy(&b, &v, 4);
    put(b);
}

void bench_end(void) {
    if (frames != FRAMES) abort();
    for (int i = 0; i < FRAMES; i++) printf("%" PRId64 "\n", times[i]);
    printf("%" PRIu64 "\n", digest);
    if (fflush(stdout)) abort();
}
