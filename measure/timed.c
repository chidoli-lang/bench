// Runs a command and writes its status and how long it took, in nanoseconds of CLOCK_MONOTONIC:
//   timed FILE [--untimed] COMMAND...
// With --untimed, for a rehearsal, no time is taken, and "-" stands in its place.
#define _POSIX_C_SOURCE 200809L
#include <spawn.h>
#include <stdio.h>
#include <string.h>
#include <sys/wait.h>
#include <time.h>

extern char **environ;

int main(int argc, char **argv) {
    if (argc < 3) return 2;
    int untimed = !strcmp(argv[2], "--untimed");
    char **command = argv + 2 + untimed;
    if (!*command) return 2;
    struct timespec begin = {0}, end = {0};
    pid_t child;
    int status, error;
    if (!untimed && clock_gettime(CLOCK_MONOTONIC, &begin)) return 1;
    if ((error = posix_spawnp(&child, command[0], NULL, NULL, command, environ))) {
        fprintf(stderr, "%s: %s\n", command[0], strerror(error));
        return 1;
    }
    if (waitpid(child, &status, 0) != child || (!untimed && clock_gettime(CLOCK_MONOTONIC, &end))) return 1;
    FILE *f = fopen(argv[1], "w");
    if (!f) return 1;
    long long time = (long long)(end.tv_sec - begin.tv_sec) * 1000000000 + end.tv_nsec - begin.tv_nsec;
    int code = WIFEXITED(status) ? WEXITSTATUS(status) : 128 + WTERMSIG(status);
    if (untimed) fprintf(f, "%d -\n", code);
    else fprintf(f, "%d %lld\n", code, time);
    return fclose(f) ? 1 : 0;
}
