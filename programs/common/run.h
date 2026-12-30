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
// Before each frame, with its number, from 0. Reads the clock last.
void bench_start(int64_t number);
// After each frame. Reads the clock first. If the answer is not 0, the program puts
// its whole state before the next frame.
int32_t bench_stop(void);
// One value of the state.
void bench_put_i64(int64_t v);
void bench_put_f32(float v);
// To be called once at the end. Without it a run is not valid.
void bench_finish(void);
#ifdef __cplusplus
}
#endif
#endif
