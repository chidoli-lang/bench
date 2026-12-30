// Runs the reference program beside the program and compares every value of the
// state after every frame, all bits of it. REFERENCE names the source.
#include REFERENCE
#include "run.h"
#include <float.h>

static uint64_t *expected;
static int64_t count, room, position, frames;

static void fail(const char *what) {
    printf("frame %" PRId64 ", value %" PRId64 ": %s\n", frames - 1, position, what);
    fflush(stdout);
    exit(1);
}

// One value of the reference program.
static void reference_value(uint64_t v) {
    if (count == room) {
        room = room ? 2 * room : 1024;
        expected = realloc(expected, (size_t)room * sizeof *expected);
        if (!expected) exit(1);
    }
    expected[count++] = v;
}

// Rounding to nearest, and very small numbers are kept. Read in the thread of the
// program, at the start and after each frame.
static void check_floats(void) {
    volatile float small = FLT_MIN, half = 0.5f, bits = 0x1p-149f;
    volatile double small_64 = DBL_MIN;
    volatile float one = 1.0f, tie = 0x1p-24f, more = 0x1.8p-24f;
    // Upward, downward and toward zero each differ in one of these.
    if (one + tie != 1.0f || -one - tie != -1.0f || one + more != 1.0f + FLT_EPSILON) fail("another rounding mode");
    if (small * half == 0 || bits * 2.0f == 0 || small_64 * 0.5 == 0) fail("small numbers become zero");
}

// The time is not looked at, so there is no clock.
int64_t bench_clock(void) { return 0; }

int32_t bench_frame(int64_t number, int64_t time) {
    (void)time;
    if (position != count) fail("values are missing");
    if (number != frames || frames == FRAMES) fail("a wrong number of a frame");
    if (number == 0) setup();
    frames++;
    count = position = 0;
    check_floats();
    frame(number);
    state();
    return 1;
}

static void put(uint64_t v) {
    if (position == count) fail("too many values");
    if (v != expected[position]) {
        printf("%016" PRIx64 " and must be %016" PRIx64 "\n", v, expected[position]);
        fail("differs");
    }
    position++;
}
void bench_put_i64(int64_t v) { put((uint64_t)v); }
void bench_put_f32(float v) {
    uint32_t b;
    memcpy(&b, &v, 4);
    put(b);
}

void bench_end(void) {
    if (position != count) fail("values are missing");
    if (frames != FRAMES) fail("frames are missing");
    printf("same: %" PRId64 " frames of %" PRId64 " values\n", frames, count);
    if (fflush(stdout)) exit(1);
}
