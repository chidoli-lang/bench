// Tests run_measure.c with a clock that gives known times. Frame i begins 10 ns before
// a full second and takes 1,000,000,025 + i ns. Without an argument the output must be
// these moments and times and the checksum of the one value 7. With one, a call comes at a wrong
// moment, and the program must stop there; if the call returns, the status is 0.
#define _POSIX_C_SOURCE 200809L
#define _DARWIN_C_SOURCE
#include <time.h>
static int fake_clock(clockid_t id, struct timespec *t);
#define clock_gettime fake_clock
#include "run_measure.c"

static int calls;
static int fake_clock(clockid_t id, struct timespec *t) {
    if (id != FRAME_CLOCK) return -1;
    int i = calls / 2;
    *t = calls++ % 2 == 0 ? (struct timespec){3 * i, 999999990} : (struct timespec){3 * i + 2, 15 + i};
    return 0;
}

int main(int argc, char **argv) {
    int wrong = argc > 1 ? atoi(argv[1]) : 0;
    if (wrong == 1) return bench_put_i64(7), 0;  // before the first frame
    if (wrong == 2) return bench_stop(), 0;      // no frame was started
    for (int64_t i = 0; i < FRAMES; i++) {
        if (wrong == 3 && i == 9) return bench_start(8), 0; // a wrong number
        bench_start(i);
        if (wrong == 4 && i == 9) return bench_start(i + 1), 0; // the frame was not stopped
        if (wrong == 5 && i == 9) return bench_put_i64(7), 0;   // in the measured time
        int32_t due = bench_stop();
        if (due != (i == FRAMES - 1 ? FRAMES : 0)) return 0;
        if (wrong == 6 && i == 9) return bench_put_f32(7.0f), 0; // between two frames
        if (wrong == 7 && i == 9) return bench_finish(), 0;      // frames are missing
    }
    if (wrong == 8) return bench_start(FRAMES), 0;
    bench_put_i64(7);
    bench_finish();
    if (wrong == 9) return bench_put_f64(7.0), 0;
    if (wrong == 10) return bench_finish(), 0;
}
