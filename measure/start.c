// Runs one program for a measurement and writes how it ended:
//   start CORE SECONDS OUTPUT END PROGRAM
// The program is bound to CORE, gets an empty environment and no input, and writes to OUTPUT, which
// must not exist. END gets one line: its status, or 128 and the number of the signal that ended it,
// and its largest resident memory in bytes. After SECONDS it is killed. The status of start is 0 if
// END was written.
#define _GNU_SOURCE
#include <fcntl.h>
#include <sched.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/prctl.h>
#include <sys/resource.h>
#include <sys/wait.h>
#include <unistd.h>

static pid_t child;
static void late(int signal) { (void)signal, kill(child, SIGKILL); }
static _Noreturn void fail(const char *what) {
    perror(what);
    _exit(127);
}

int main(int argc, char **argv) {
    char *end_core, *end_seconds;
    long core = argc == 6 ? strtol(argv[1], &end_core, 10) : -1;
    long seconds = argc == 6 ? strtol(argv[2], &end_seconds, 10) : 0;
    if (core < 0 || core >= CPU_SETSIZE || *end_core || seconds < 1 || seconds > 86400 || *end_seconds) {
        fputs("use: start CORE SECONDS OUTPUT END PROGRAM\n", stderr);
        return 2;
    }
    child = fork();
    if (child < 0) fail("fork");
    if (!child) {
        // So that no program goes on when start is killed.
        if (prctl(PR_SET_PDEATHSIG, SIGKILL)) fail("prctl");
        cpu_set_t set;
        CPU_ZERO(&set);
        CPU_SET((size_t)core, &set);
        if (sched_setaffinity(0, sizeof set, &set)) fail("core");
        int in = open("/dev/null", O_RDONLY), out = open(argv[3], O_WRONLY | O_CREAT | O_EXCL, 0644);
        if (in < 0 || out < 0) fail(argv[3]);
        if (dup2(in, 0) < 0 || dup2(out, 1) < 0) fail("dup2");
        if (in > 2) close(in);
        if (out > 2) close(out);
        char *const name[] = {"program", NULL}, *const nothing[] = {NULL};
        execve(argv[5], name, nothing);
        fail(argv[5]);
    }
    signal(SIGALRM, late);
    alarm((unsigned)seconds);
    int status;
    struct rusage used;
    while (wait4(child, &status, 0, &used) < 0) {}
    alarm(0);
    FILE *f = fopen(argv[4], "wx");
    if (!f) fail(argv[4]);
    // Linux gives units of 1,024 bytes.
    fprintf(f, "%d %lld\n", WIFSIGNALED(status) ? 128 + WTERMSIG(status) : WEXITSTATUS(status), (long long)used.ru_maxrss * 1024);
    if (fclose(f)) fail(argv[4]);
}
