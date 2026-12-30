// Tests run_measure.c with a clock that gives known times. Frame i begins 10 ns before
// a full second and takes 1,000,000,025 + i ns. Without an argument the output must be
// these times and the checksum of the one value 7. With one, a call comes at a wrong
// moment, and the program must stop.
#define _POSIX_C_SOURCE 200809L
#include <time.h>
static int fake_clock(clockid_t id, struct timespec *t);
#define clock_gettime fake_clock
#include "run_measure.c"

static int calls;
static int fake_clock(clockid_t id, struct timespec *t) {
    if (id != CLOCK_MONOTONIC) return -1;
    int i = calls / 2;
    *t = calls++ % 2 == 0 ? (struct timespec){3 * i, 999999990} : (struct timespec){3 * i + 2, 15 + i};
    return 0;
}

int main(int argc, char **argv) {
    int wrong = argc > 1 ? atoi(argv[1]) : 0;
    if (wrong == 1) bench_put_i64(7);  // before the first frame
    if (wrong == 2) bench_stop();      // no frame was started
    for (int64_t i = 0; i < FRAMES; i++) {
        bench_start(wrong == 3 && i == 9 ? 8 : i);
        if (wrong == 4 && i == 9) bench_start(i + 1); // the frame was not stopped
        if (wrong == 5 && i == 9) bench_put_i64(7);   // in the measured time
        int32_t due = bench_stop();
        if (due != (i == FRAMES - 1 ? FRAMES : 0)) return 0;
        if (wrong == 6 && i == 9) bench_put_f32(7.0f); // between two frames
        if (wrong == 7 && i == 9) bench_finish();      // frames are missing
    }
    if (wrong == 8) bench_start(FRAMES);
    bench_put_i64(7);
    bench_finish();
    if (wrong == 9) bench_put_f64(7.0);
    if (wrong == 10) bench_finish();
}
