// The control of METHOD.md, "One measurement": a fixed program that runs before the programs of
// each round. It is no entry. Its work never changes, so if its times do, the machine did.
// A frame goes eight times through 1 MiB and computes with each number and the one before it,
// so no step can be done before the last one. Its time depends on the clock rate and the caches.
#include "../programs/common/run.h"

enum { FRAMES = 1050, COUNT = 131072, PASSES = 8 };
static uint64_t a[COUNT], results[FRAMES];

int main(void) {
    uint64_t h = (uint64_t)bench_bias() + 1;
    for (int64_t i = 0; i < COUNT; i++) {
        h = h * UINT64_C(6364136223846793005) + UINT64_C(1442695040888963407);
        a[i] = h;
    }
    for (int64_t frame = 0; frame < FRAMES; frame++) {
        bench_start(frame);
        for (int64_t p = 0; p < PASSES; p++) {
            for (int64_t i = 0; i < COUNT; i++) {
                h = (h ^ a[i]) * UINT64_C(1099511628211);
                a[i] = h;
            }
        }
        results[frame] = h;
        if (bench_stop()) {
            for (int64_t i = 0; i < FRAMES; i++) bench_put_i64((int64_t)results[i]);
            for (int64_t i = 0; i < COUNT; i++) bench_put_i64((int64_t)a[i]);
        }
    }
    bench_finish();
}
