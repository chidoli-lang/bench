// What reading the clock costs (METHOD.md, "What is measured"): frames with nothing in them, with the
// clock and output of all programs. Their time is the part of the two readings that is in every frame.
#include "../programs/common/run.h"

enum { FRAMES = 1050 };

int main(void) {
    for (int64_t frame = 0; frame < FRAMES; frame++) {
        bench_start(frame);
        if (bench_stop()) bench_put_i64(bench_bias());
    }
    bench_finish();
}
