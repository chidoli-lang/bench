// run_measure.c for the separate run that measures how much of a frame of `sprites` is the
// drawing function (METHOD.md, rule 3). The program calls this sprites_draw, which reads the same
// clock before and after the real one, the same source compiled with the same options under
// another name. At the end the nanoseconds of each call go to the standard error, one
// line for each frame; the standard output is that of run_measure.c. The two readings more are in
// the time of the frame, so no other figure is taken from this run.
#define bench_finish measure_finish
#include "run_measure.c"
#undef bench_finish
#include "../../shared/sprites_draw.h"

uint64_t real_draw(struct Screen *screen, const struct Rect *rects, int64_t count);
void bench_finish(void);
static int64_t draws[FRAMES], drawn;

uint64_t sprites_draw(struct Screen *screen, const struct Rect *rects, int64_t count) {
    if (!running || drawn != frames) abort();
    int64_t from = now();
    uint64_t sum = real_draw(screen, rects, count);
    draws[drawn++] = now() - from;
    return sum;
}

void bench_finish(void) {
    if (drawn != FRAMES) abort();
    measure_finish();
    for (int i = 0; i < FRAMES; i++) fprintf(stderr, "%" PRId64 "\n", draws[i]);
    if (ferror(stderr)) abort();
}
