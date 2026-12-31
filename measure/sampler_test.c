// Tests how long sampler.c asks to sleep, with a sleep of its own that takes no time. It must be
// 10 ms each time; after the fifth it is asked to end. So there are seven samples.
#define _POSIX_C_SOURCE 200809L
#define _DARWIN_C_SOURCE
#include <time.h>
static int test_sleep(const struct timespec *length, struct timespec *rest);
#define nanosleep test_sleep
#include SAMPLER

static int test_sleep(const struct timespec *length, struct timespec *rest) {
    static int times;
    (void)rest;
    if (length->tv_sec != 0 || length->tv_nsec != 10000000) {
        printf("another pause\n");
        exit(1);
    }
    if (++times == 5) stopped = 1;
    return 0;
}
