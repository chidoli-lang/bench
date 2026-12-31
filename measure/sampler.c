// The second program of METHOD.md, "The machine": it runs beside a measured program and writes
// down what the system reports about the processor.
//   sampler PROCESS PAUSE FILE...     PAUSE in milliseconds, 1 to 1000
// About every PAUSE it reads each FILE, which must hold one whole number of at most 18 digits,
// with or without a minus, and the end of its line, and nothing else. A line of its output is the
// time by FRAME_CLOCK in nanoseconds, the clock of the frames in run_measure.c, before the files are read, the
// time after that, and the numbers. "-" stands for a file that could not be read or held something
// else at that moment: not recorded, which never means that nothing happened. A FILE named "-" is
// never recorded. On the Mac two names are no files: "warning" is the level of the thermal warning of
// the whole system, as `pmset -g therm` gives it, and "pressure" the level of the thermal pressure, 0 for
// nominal to 4 (libkern/OSThermalNotification.h). A warning that the system never gave is "-". A sample
// speaks for the time since the last one: a level above 0 that was there then and is gone now is given once more, and if
// there was none then and is none now, but the system says that it changed, one came and went. That is 255, unknown.
// A pressure that cannot be read is "-" whatever was before.
// The first reading is done before it says "ready". At SIGTERM or SIGINT it reads once more and
// ends, so there is always one reading before a run and one after it. It does the same when PROCESS
// is gone, which is the script that uses it, so that it does not stay behind. It prints only at its
// end, so that it writes nothing during a run.
#define _POSIX_C_SOURCE 200809L
#define _DARWIN_C_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#ifdef __APPLE__
#include <IOKit/pwr_mgt/IOPMLib.h>
#include <libkern/OSThermalNotification.h>
#include <notify.h>
#define FRAME_CLOCK CLOCK_MONOTONIC_RAW
#else
#define FRAME_CLOCK CLOCK_MONOTONIC
#endif

enum { MOST_FILES = 8, MOST_SAMPLES = 1 << 18, MOST_DIGITS = 18 };
static struct sample {
    int64_t before, after, value[MOST_FILES];
} samples[MOST_SAMPLES];
static int64_t count;
static int files, file[MOST_FILES];
enum { UNKNOWN = 255 }; // IOPM.h
enum { NOTHING = -1, WARNING = -2, PRESSURE = -3 }; // in place of a file
#define MISSING INT64_MIN // no number of at most MOST_DIGITS digits
static volatile sig_atomic_t stopped;

static void stop(int signal) { (void)signal, stopped = 1; }
static _Noreturn void fail(const char *what, const char *which) {
    fprintf(stderr, "sampler: %s: %s\n", what, which);
    exit(1);
}
static int64_t now(void) {
    struct timespec t;
    int64_t ns;
    if (clock_gettime(FRAME_CLOCK, &t)) fail("no clock", strerror(errno));
    if (__builtin_mul_overflow((int64_t)t.tv_sec, INT64_C(1000000000), &ns) || __builtin_add_overflow(ns, (int64_t)t.tv_nsec, &ns)) {
        fail("clock", "too large");
    }
    return ns;
}
// The whole file must be one number and the end of its line. Without that end a part may be
// missing, so it is no number.
static int64_t number(int from) {
    char text[MOST_DIGITS + 3];
    ssize_t n = pread(from, text, sizeof text, 0), i = 0;
    int minus = n > 0 && text[0] == '-';
    int64_t v = 0;
    for (i = minus; i < n && text[i] >= '0' && text[i] <= '9'; i++) {
        if (i - minus == MOST_DIGITS) return MISSING;
        v = v * 10 + (text[i] - '0');
    }
    if (i == minus || i != n - 1 || text[i] != '\n') return MISSING;
    return minus ? -v : v;
}
#ifdef __APPLE__
static struct level { int token; int64_t last; } warning = {0, MISSING}, pressure = {0, MISSING};
static void watch(struct level *l, const char *name) {
    // The first check always says that something changed.
    int first;
    if (notify_register_check(name, &l->token) || notify_check(l->token, &first)) fail(name, "not readable");
}
static int64_t heat(int what) {
    struct level *l = what == WARNING ? &warning : &pressure;
    // First whether it changed, so that a change after this is seen the next time.
    int changed;
    if (notify_check(l->token, &changed)) fail("the heat", "not readable");
    int64_t last = l->last, level = MISSING;
    if (what == WARNING) {
        uint32_t given;
        IOReturn result = IOPMGetThermalWarningLevel(&given);
        if (result != kIOReturnSuccess && result != kIOReturnNotFound) fail("the thermal warning", "not readable");
        if (result == kIOReturnSuccess) level = given;
    } else {
        uint64_t state;
        if (!notify_get_state(l->token, &state) && state <= INT32_MAX) level = (int64_t)state;
    }
    l->last = level;
    if (what == PRESSURE && level == MISSING) return MISSING; // it always has a level, so nobody knows this one
    return level > 0 ? level : last > 0 ? last : changed ? UNKNOWN : level;
}
#else
static int64_t heat(int what) { return (void)what, MISSING; }
#endif
static int64_t value(int from) { return from >= 0 ? number(from) : from == NOTHING ? MISSING : heat(from); }
static void read_all(void) {
    if (count == MOST_SAMPLES) fail("too many samples", "stopped");
    struct sample *s = &samples[count];
    s->before = now();
    for (int k = 0; k < files; k++) s->value[k] = value(file[k]);
    s->after = now();
    count++;
}

int main(int argc, char **argv) {
    char *end, *end_pause;
    long process = argc > 3 ? strtol(argv[1], &end, 10) : 0;
    long pause = argc > 3 ? strtol(argv[2], &end_pause, 10) : 0;
    files = argc - 3;
    if (process < 2 || process > INT32_MAX || *end || pause < 1 || pause > 1000 || *end_pause || files > MOST_FILES) {
        fail("use", "sampler PROCESS PAUSE FILE...");
    }
    for (int k = 0; k < files; k++) {
        if (!strcmp(argv[k + 3], "-")) {
            file[k] = NOTHING;
            continue;
        }
#ifdef __APPLE__
        if (!strcmp(argv[k + 3], "warning")) {
            watch(&warning, kIOPMThermalWarningNotificationKey);
            file[k] = WARNING;
            continue;
        }
        if (!strcmp(argv[k + 3], "pressure")) {
            watch(&pressure, kOSThermalNotificationPressureLevelName);
            file[k] = PRESSURE;
            continue;
        }
#endif
        // One that is not there at the start is an error of the call, not a missing value.
        if ((file[k] = open(argv[k + 3], O_RDONLY)) < 0) fail(argv[k + 3], strerror(errno));
    }
    struct sigaction action = {.sa_handler = stop};
    sigemptyset(&action.sa_mask);
    if (sigaction(SIGTERM, &action, NULL) || sigaction(SIGINT, &action, NULL)) fail("signals", strerror(errno));
    memset(samples, 1, sizeof samples); // so that no page of it is new during a run
    struct timespec length = {pause / 1000, pause % 1000 * 1000000};

    read_all();
    fputs("ready\n", stderr);
    while (!stopped && !kill((pid_t)process, 0)) {
        if (nanosleep(&length, NULL) && errno != EINTR) fail("no pause", strerror(errno));
        read_all();
    }
    read_all(); // begins after the signal

    for (int64_t i = 0; i < count; i++) {
        printf("%" PRId64 " %" PRId64, samples[i].before, samples[i].after);
        for (int k = 0; k < files; k++) samples[i].value[k] == MISSING ? printf(" -") : printf(" %" PRId64, samples[i].value[k]);
        putchar('\n');
    }
    if (fflush(stdout) || ferror(stdout)) fail("output", "not written");
}
