// The second program of METHOD.md, "The machine": it runs beside a measured program and writes
// down what the system reports about the processor.
//   sampler PAUSE FILE...     PAUSE in milliseconds, 1 to 1000
// About every PAUSE it reads each FILE, which must hold one whole number. A line of its output
// is the time by CLOCK_MONOTONIC in nanoseconds, the clock of the frames, before the files are read,
// the time after that, and the numbers. "-" stands for a file that could not be read or held
// something else at that moment: not recorded, which never means that nothing happened.
// It stops at SIGTERM or SIGINT, or when its input ends, so that it does not stay behind when
// the script that started it is gone. Only then it prints, so that it writes nothing during a run.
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

enum { MOST_FILES = 8, MOST_SAMPLES = 1 << 18 };
static struct sample {
    int64_t before, after, value[MOST_FILES];
} samples[MOST_SAMPLES];
#define MISSING INT64_MIN
static volatile sig_atomic_t stopped;

static void stop(int signal) { (void)signal, stopped = 1; }
static _Noreturn void fail(const char *what, const char *which) {
    fprintf(stderr, "sampler: %s: %s\n", what, which);
    exit(1);
}
static int64_t now(void) {
    struct timespec t;
    if (clock_gettime(CLOCK_MONOTONIC, &t)) fail("no clock", strerror(errno));
    return (int64_t)t.tv_sec * 1000000000 + t.tv_nsec;
}
static int64_t number(int file) {
    char text[64];
    ssize_t n = pread(file, text, sizeof text - 1, 0);
    if (n <= 0 || n == sizeof text - 1) return MISSING;
    text[n] = 0;
    char *end;
    errno = 0;
    long long v = strtoll(text, &end, 10);
    if (errno || end == text || (*end && strcmp(end, "\n"))) return MISSING;
    return v;
}

int main(int argc, char **argv) {
    char *end;
    long pause = argc > 2 ? strtol(argv[1], &end, 10) : 0;
    int files = argc - 2, file[MOST_FILES];
    if (pause < 1 || pause > 1000 || *end || files > MOST_FILES) fail("use", "sampler PAUSE FILE...");
    for (int k = 0; k < files; k++) {
        // One that is not there at the start is an error of the call, not a missing value.
        if ((file[k] = open(argv[k + 2], O_RDONLY)) < 0) fail(argv[k + 2], strerror(errno));
    }
    struct sigaction action = {.sa_handler = stop};
    sigaction(SIGTERM, &action, NULL);
    sigaction(SIGINT, &action, NULL);
    memset(samples, 1, sizeof samples); // so that no page of it is new during a run
    fputs("ready\n", stderr);

    int64_t count = 0;
    // Asked without waiting: poll does not say on a Mac that the other end of a pipe was closed.
    int flags = fcntl(STDIN_FILENO, F_GETFL);
    if (flags < 0 || fcntl(STDIN_FILENO, F_SETFL, flags | O_NONBLOCK) < 0) fail("input", strerror(errno));
    struct timespec length = {pause / 1000, pause % 1000 * 1000000};
    while (!stopped) {
        if (count == MOST_SAMPLES) fail("too many samples", "stopped");
        struct sample *s = &samples[count];
        s->before = now();
        for (int k = 0; k < files; k++) s->value[k] = number(file[k]);
        s->after = now();
        count++;
        if (nanosleep(&length, NULL) && errno != EINTR) fail("no pause", strerror(errno));
        char text[64];
        ssize_t got = read(STDIN_FILENO, text, sizeof text);
        if (got == 0) break;
        if (got < 0 && errno != EAGAIN && errno != EINTR) fail("input", strerror(errno));
    }
    for (int64_t i = 0; i < count; i++) {
        printf("%" PRId64 " %" PRId64, samples[i].before, samples[i].after);
        for (int k = 0; k < files; k++) samples[i].value[k] == MISSING ? printf(" -") : printf(" %" PRId64, samples[i].value[k]);
        putchar('\n');
    }
    if (fflush(stdout) || ferror(stdout)) fail("output", "not written");
}
