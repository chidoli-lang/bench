// The common part of the reference programs. They are the simplest programs
// that follow the descriptions in workloads/, made to be right, not fast, and
// they are never measured.
//
//   <program>            prints the checksum
//   <program> trace      prints the digest of the state after each frame
//   <program> state N    writes the state after N frames, 8 bytes per value,
//                        lowest byte first
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { WARMUP = 50, MEASURED = 1000, FRAMES = WARMUP + MEASURED };

static uint64_t digest = UINT64_C(14695981039346656037);
static int writing;

// One value: into the digest, or to the output.
static void put_u64(uint64_t v) {
    if (writing) {
        unsigned char b[8];
        for (int i = 0; i < 8; i++) b[i] = (unsigned char)(v >> (8 * i));
        if (fwrite(b, 1, 8, stdout) != 8) exit(1);
    } else {
        digest = (digest ^ v) * UINT64_C(1099511628211);
    }
}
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

int main(int argc, char **argv) {
    int trace = argc == 2 && strcmp(argv[1], "trace") == 0;
    int64_t frames = argc == 3 && strcmp(argv[1], "state") == 0 ? atoll(argv[2]) : FRAMES;
    if (argc != 1 && !trace && argc != 3) return 2;
    setup();
    for (int64_t i = 0; i < frames; i++) {
        frame(i);
        if (trace) {
            uint64_t kept = digest;
            digest = UINT64_C(14695981039346656037);
            state();
            printf("%" PRId64 " %" PRIu64 "\n", i, digest);
            digest = kept;
        }
    }
    writing = argc == 3;
    state();
    if (argc == 1) printf("%" PRIu64 "\n", digest);
    return 0;
}
