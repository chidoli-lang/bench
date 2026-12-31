// The second program of METHOD.md, "The machine": it runs beside a measured program and writes
// down what the system reports about the processor.
//   sampler PROCESS PAUSE FILE...     PAUSE in milliseconds, 1 to 1000
// About every PAUSE it reads each FILE, which must hold one whole number of at most 18 digits,
// with or without a minus, and the end of its line, and nothing else. A line of its output is the
// time by CLOCK_MONOTONIC in nanoseconds, the clock of the frames, before the files are read, the
// time after that, and the numbers. "-" stands for a file that could not be read or held something
// else at that moment: not recorded, which never means that nothing happened.
// The first reading is done before it says "ready". At SIGTERM or SIGINT it reads once more and
// ends, so there is always one reading before a run and one after it. It does the same when PROCESS
// is gone, which is the script that uses it, so that it does not stay behind. It prints only at its
// end, so that it writes nothing during a run.
#define _POSIX_C_SOURCE 200809L
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

enum { MOST_FILES = 8, MOST_SAMPLES = 1 << 18, MOST_DIGITS = 18 };
static struct sample {
    int64_t before, after, value[MOST_FILES];
} samples[MOST_SAMPLES];
static int64_t count;
static int files, file[MOST_FILES];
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
    if (clock_gettime(CLOCK_MONOTONIC, &t)) fail("no clock", strerror(errno));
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
static void read_all(void) {
    if (count == MOST_SAMPLES) fail("too many samples", "stopped");
    struct sample *s = &samples[count];
    s->before = now();
    for (int k = 0; k < files; k++) s->value[k] = number(file[k]);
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
