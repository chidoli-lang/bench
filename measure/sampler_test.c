// Tests how long sampler.c asks to sleep, with a sleep of its own that takes no time. It must be
// 10 ms each time; after the fifth it is asked to end. So there are seven samples. On the Mac the thermal warning is
// made here too: there is none, none, none but it changed, 5, then 0, 0, and 0 but it changed.
#define _POSIX_C_SOURCE 200809L
#define _DARWIN_C_SOURCE
#include <time.h>
static int test_sleep(const struct timespec *length, struct timespec *rest);
#define nanosleep test_sleep
#ifdef __APPLE__
#include <IOKit/pwr_mgt/IOPMLib.h>
#include <notify.h>
static uint32_t test_check(int token, int *changed);
static IOReturn test_warning(uint32_t *level);
#define notify_check test_check
#define IOPMGetThermalWarningLevel test_warning
#endif
#include SAMPLER

#ifdef __APPLE__
static int warnings;
static uint32_t test_check(int token, int *changed) {
    static int checks;
    (void)token;
    *changed = (int[]){1, 0, 0, 1, 1, 1, 0, 1}[checks++]; // the first is before all samples
    return 0;
}
static IOReturn test_warning(uint32_t *level) {
    int i = warnings++;
    *level = i == 3 ? 5 : 0;
    return i < 3 ? kIOReturnNotFound : kIOReturnSuccess;
}
#endif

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
