// Runs a command and writes its status and how long it took, in nanoseconds of CLOCK_MONOTONIC:
//   timed FILE COMMAND...
#define _POSIX_C_SOURCE 200809L
#include <spawn.h>
#include <stdio.h>
#include <string.h>
#include <sys/wait.h>
#include <time.h>

extern char **environ;

int main(int argc, char **argv) {
    if (argc < 3) return 2;
    struct timespec begin, end;
    pid_t child;
    int status, error;
    if (clock_gettime(CLOCK_MONOTONIC, &begin)) return 1;
    if ((error = posix_spawnp(&child, argv[2], NULL, NULL, argv + 2, environ))) {
        fprintf(stderr, "%s: %s\n", argv[2], strerror(error));
        return 1;
    }
    if (waitpid(child, &status, 0) != child || clock_gettime(CLOCK_MONOTONIC, &end)) return 1;
    FILE *f = fopen(argv[1], "w");
    if (!f) return 1;
    long long time = (long long)(end.tv_sec - begin.tv_sec) * 1000000000 + end.tv_nsec - begin.tv_nsec;
    fprintf(f, "%d %lld\n", WIFEXITED(status) ? WEXITSTATUS(status) : 128 + WTERMSIG(status), time);
    return fclose(f) ? 1 : 0;
}
