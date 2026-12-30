// What every program calls outside its own language: the clock and the output.
// Two files define it. A program is built with run_measure.c to be measured and
// with run_check.c to be compared with the reference program; its own source and
// options are the same both times.
#ifndef RUN_H
#define RUN_H
#include "../../shared/bias.h"
#ifdef __cplusplus
extern "C" {
#endif
// Nanoseconds of the monotonic clock.
int64_t bench_clock(void);
// To be called after each frame, outside its time: the number of the frame, from 0,
// and its nanoseconds. If the answer is not 0, the program puts its whole state.
int32_t bench_frame(int64_t number, int64_t time);
// One value of the state.
void bench_put_i64(int64_t v);
void bench_put_f32(float v);
// To be called once at the end. Without it a run is not valid.
void bench_end(void);
#ifdef __cplusplus
}
#endif
#endif
