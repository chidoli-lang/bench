// For run_check.c and run_floats.c, which define fail() before it.
#include <float.h>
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
