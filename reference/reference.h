// The common part of the reference programs. They are the simplest programs
// that follow the descriptions in workloads/, made to be right, not fast, and
// they are never measured.
//
//   <program>            prints the checksum
//   <program> trace      prints the digest of the state after each frame
//   <program> state N    writes the state after N frames
//   <program> results    writes the results of all frames
//   <program> items N    writes single results of the frame N: in maps for each
//                        lookup 1 or 0 (found or not) and the value used, in
//                        orders each answer, in sprites each rectangle in the
//                        order of the list (x, y, width, height, color) and
//                        then each pixel; nothing in the others
// What is written has 8 bytes per value, lowest byte first.
//
// With REFERENCE_LIBRARY there is no main; programs/common/run_check.c then
// takes each value and compares it with that of a program to be measured, and
// programs/common/map_steps.c each single result of maps.
#include "../shared/bias.h"
#include <errno.h>
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { WARMUP = 50, MEASURED = 1000, FRAMES = WARMUP + MEASURED };

#ifdef REFERENCE_LIBRARY
static void reference_value(uint64_t v);
static inline void put_u64(uint64_t v) { reference_value(v); }
static inline void put_item(int64_t v);
#else
static uint64_t digest = UINT64_C(14695981039346656037);
static enum { DIGEST, WRITE, SKIP } mode;
static int items; // whether put_item writes

static void write_u64(uint64_t v) {
    unsigned char b[8];
    for (int i = 0; i < 8; i++) b[i] = (unsigned char)(v >> (8 * i));
    if (fwrite(b, 1, 8, stdout) != 8) exit(1);
}
// One value: into the digest, or to the output.
static void put_u64(uint64_t v) {
    if (mode == WRITE) {
        write_u64(v);
    } else if (mode == DIGEST) {
        digest = (digest ^ v) * UINT64_C(1099511628211);
    }
}
static inline void put_item(int64_t v) {
    if (items) write_u64((uint64_t)v);
}
#endif
static inline void put_i64(int64_t v) { put_u64((uint64_t)v); }
static inline void put_f32(float v) {
    uint32_t b;
    memcpy(&b, &v, 4);
    put_u64(b);
}
static inline void put_f64(double v) {
    uint64_t b;
    memcpy(&b, &v, 8);
    put_u64(b);
}
static inline void *zeros(size_t count, size_t size) {
    void *p = calloc(count, size);
    if (!p) exit(1);
    return p;
}

static void setup(void);
static void frame(int64_t number); // does one frame and puts its results
static void state(void);           // puts the state
#ifdef EXTRA_MODES
static int extra(int argc, char **argv); // -1 if the arguments are not for it
#endif

#ifndef REFERENCE_LIBRARY
static int64_t number_of(const char *s, int64_t max) {
    char *end;
    errno = 0;
    long long n = strtoll(s, &end, 10);
    if (errno || end == s || *end || n < 0 || n > max) {
        fprintf(stderr, "a number from 0 to %" PRId64 " is needed\n", max);
        exit(2);
    }
    return n;
}

int main(int argc, char **argv) {
    const char *what = argc > 1 ? argv[1] : "";
#ifdef EXTRA_MODES
    int status = extra(argc, argv);
    if (status >= 0) return status || fflush(stdout) || ferror(stdout) ? 1 : 0;
#endif
    int trace = argc == 2 && strcmp(what, "trace") == 0;
    int results = argc == 2 && strcmp(what, "results") == 0;
    int want_state = argc == 3 && strcmp(what, "state") == 0;
    int want_items = argc == 3 && strcmp(what, "items") == 0;
    if (argc != 1 && !trace && !results && !want_state && !want_items) {
        fprintf(stderr, "usage: %s [trace | results | state N | items N]\n", argv[0]);
        return 2;
    }
    int64_t frames = want_state ? number_of(argv[2], FRAMES) : want_items ? number_of(argv[2], FRAMES - 1) + 1 : FRAMES;
    if (results) mode = WRITE;
    if (want_state || want_items) mode = SKIP;
    setup();
    for (int64_t i = 0; i < frames; i++) {
        items = want_items && i == frames - 1;
        frame(i);
        if (trace) {
            uint64_t kept = digest;
            digest = UINT64_C(14695981039346656037);
            state();
            printf("%" PRId64 " %" PRIu64 "\n", i, digest);
            digest = kept;
        }
    }
    if (want_state) mode = WRITE;
    if (argc == 1 || want_state) state();
    if (argc == 1) printf("%" PRIu64 "\n", digest);
    return fflush(stdout) || ferror(stdout) ? 1 : 0;
}
#endif
