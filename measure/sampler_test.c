// Tests how long sampler.c asks to sleep, with a sleep of its own that takes no time. It must be
// 10 ms each time; after the fifth it is asked to end. So there are seven samples. On the Mac the thermal warning is
// made here too: there is none, none, none but it changed, 5, then 0, 0, and 0 but it changed. The
// thermal pressure is 0, 2, not readable, 0 but it changed, 2, then 0, 0.
#define _POSIX_C_SOURCE 200809L
#define _DARWIN_C_SOURCE
#include <time.h>
static int test_sleep(const struct timespec *length, struct timespec *rest);
#define nanosleep test_sleep
#ifdef __APPLE__
#include <IOKit/pwr_mgt/IOPMLib.h>
#include <notify.h>
static uint32_t test_check(int token, int *changed);
static uint32_t test_register(const char *name, int *token);
static uint32_t test_state(int token, uint64_t *state);
static IOReturn test_warning(uint32_t *level);
#define notify_check test_check
#define notify_register_check test_register
#define notify_get_state test_state
#define IOPMGetThermalWarningLevel test_warning
#endif
#include SAMPLER

#ifdef __APPLE__
static int warnings;
static uint32_t test_register(const char *name, int *token) {
    *token = !strcmp(name, kOSThermalNotificationPressureLevelName);
    return 0;
}
static uint32_t test_check(int token, int *changed) {
    static int checks[2];
    // The first is before all samples.
    *changed = (int[2][8]){{1, 0, 0, 1, 1, 1, 0, 1}, {1, 0, 1, 1, 1, 1, 1, 0}}[token][checks[token]++];
    return 0;
}
static uint32_t test_state(int token, uint64_t *state) {
    static int states;
    int i = states++;
    *state = i == 1 || i == 4 ? 2 : 0;
    return token != 1 || i == 2;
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
