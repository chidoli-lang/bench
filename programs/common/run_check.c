// Runs the reference program beside the program and compares every value of the
// results and the state after every frame, all bits of it. REFERENCE names the source.
enum { items = 0 }; // sprites.c gives single results only if it is set; none are needed here
#ifdef DRAWS
#include "draw_check.h"
#else
#include REFERENCE
static int running;
#endif
#include "run.h"
#include <float.h>

static uint64_t *expected;
static int64_t count, space, position, frames;

static void fail(const char *what) {
    printf("after %" PRId64 " whole frames, value %" PRId64 ": %s\n", frames, position, what);
    fflush(stdout);
    exit(1);
}

// One value of the reference program.
static void reference_value(uint64_t v) {
    if (count == space) {
        space = space ? 2 * space : 1024;
        expected = realloc(expected, (size_t)space * sizeof *expected);
        if (!expected) exit(1);
    }
    expected[count++] = v;
}

// maps: what each lookup finds. map_steps.c compares it, since a program does not say it.
__attribute__((unused)) static inline void put_item(int64_t v) { (void)v; }

// Rounding to nearest, and very small numbers are kept. Read in the thread of the
// program: when it asks for bias, before and after each frame, and at the end. So
// the reference program runs with the right settings too.
static void check_floats(void) {
    volatile float small = FLT_MIN, half = 0.5f, bits = 0x1p-149f;
    volatile double small_64 = DBL_MIN;
    volatile float one = 1.0f, tie = 0x1p-24f, more = 0x1.8p-24f;
    // Upward, downward and toward zero each differ in one of these.
    if (one + tie != 1.0f || -one - tie != -1.0f || one + more != 1.0f + FLT_EPSILON) fail("another rounding mode");
    // And as the processor has it: the rounding mode, and no setting for small numbers.
#if defined(__x86_64__)
    if (__builtin_ia32_stmxcsr() & 0xE040) fail("another setting for floating-point numbers");
#elif defined(__aarch64__)
    uint64_t setting;
    __asm__ volatile("mrs %0, fpcr" : "=r"(setting));
    if (setting & 0x1C00000) fail("another setting for floating-point numbers");
#else
#error "how is the rounding mode read here?"
#endif
    if (small * half == 0 || bits * 2.0f == 0 || small_64 * 0.5 == 0) fail("small numbers become zero");
}

// In place of shared/bias.c.
int64_t bench_bias(void) {
    check_floats();
    return 0;
}

// There is no clock.
void bench_start(int64_t number) {
    if (running) fail("a frame was not stopped");
    if (position != count) fail("values are missing");
    if (number != frames || frames == FRAMES) fail("a wrong number of a frame");
    check_floats();
    running = 1;
}

int32_t bench_stop(void) {
    if (!running) fail("no frame was started");
    running = 0;
    check_floats();
    if (frames == 0) setup();
    count = position = 0;
    frame(frames);
#ifdef DRAWS
    compare_drawing();
#endif
    state();
    frames++;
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
void bench_put_f64(double v) {
    uint64_t b;
    memcpy(&b, &v, 8);
    put(b);
}

void bench_finish(void) {
    check_floats();
    if (running) fail("a frame was not stopped");
    if (position != count) fail("values are missing");
    if (frames != FRAMES) fail("frames are missing");
    printf("same: %" PRId64 " frames of %" PRId64 " values\n", frames, count);
    if (fflush(stdout) || ferror(stdout)) exit(1);
}
