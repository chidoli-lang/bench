// Runs one program for a measurement and writes how it ended:
//   start CORE SECONDS OUTPUT END PROGRAM
// The program is bound to CORE, gets an empty environment and no input, and writes to OUTPUT, which
// must not exist. END gets one line: its status, or 128 and the number of the signal that ended it,
// and its largest resident memory in bytes. With - for OUTPUT it writes where start does, and END
// gets no memory: that is for a rehearsal, which keeps no figures.
// The program is killed with all processes it began, after SECONDS, when start gets a signal and when the
// script that called start is gone. What it left behind is killed too. The status of start is 0
// if END was written.
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <sched.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/prctl.h>
#include <sys/resource.h>
#include <sys/wait.h>
#include <unistd.h>

static volatile pid_t child;
// The program is the first process of its group.
static void end(int signal) {
    (void)signal;
    if (child > 0) kill(-child, SIGKILL), kill(child, SIGKILL);
}
// Has the process killed when its parent ends, also if that has happened already.
static int with_parent(pid_t parent, int signal) { return !prctl(PR_SET_PDEATHSIG, signal) && getppid() == parent; }
static _Noreturn void fail(const char *what) {
    perror(what);
    _exit(127);
}

int main(int argc, char **argv) {
    pid_t caller = getppid(), self = getpid();
    char *end_core, *end_seconds;
    long core = argc == 6 ? strtol(argv[1], &end_core, 10) : -1;
    long seconds = argc == 6 ? strtol(argv[2], &end_seconds, 10) : 0;
    if (core < 0 || core >= CPU_SETSIZE || *end_core || seconds < 1 || seconds > 86400 || *end_seconds) {
        fputs("use: start CORE SECONDS OUTPUT END PROGRAM\n", stderr);
        return 2;
    }
    int kept = strcmp(argv[3], "-") != 0;
    // No signal comes before the handlers know the program.
    sigset_t ours, before;
    sigemptyset(&ours);
    sigaddset(&ours, SIGALRM), sigaddset(&ours, SIGTERM), sigaddset(&ours, SIGINT), sigaddset(&ours, SIGHUP);
    if (sigprocmask(SIG_BLOCK, &ours, &before)) fail("signals");
    child = fork();
    if (child < 0) fail("fork");
    if (!child) {
        if (setpgid(0, 0) || !with_parent(self, SIGKILL) || sigprocmask(SIG_SETMASK, &before, NULL)) fail("parent");
        cpu_set_t set;
        CPU_ZERO(&set);
        CPU_SET((size_t)core, &set);
        if (sched_setaffinity(0, sizeof set, &set)) fail("core");
        int in = open("/dev/null", O_RDONLY), out = kept ? open(argv[3], O_WRONLY | O_CREAT | O_EXCL, 0644) : 1;
        if (in < 0 || out < 0) fail(argv[3]);
        if (dup2(in, 0) < 0 || dup2(out, 1) < 0) fail("dup2");
        if (in > 2) close(in);
        if (out > 2) close(out);
        char *const name[] = {"program", NULL}, *const nothing[] = {NULL};
        execve(argv[5], name, nothing);
        fail(argv[5]);
    }
    setpgid(child, child); // the program does it too; whichever comes first
    struct sigaction action = {.sa_handler = end};
    sigemptyset(&action.sa_mask);
    if (sigaction(SIGALRM, &action, NULL) || sigaction(SIGTERM, &action, NULL) || sigaction(SIGINT, &action, NULL) ||
        sigaction(SIGHUP, &action, NULL) || !with_parent(caller, SIGTERM)) {
        end(0);
        fail("signals");
    }
    alarm((unsigned)seconds);
    if (sigprocmask(SIG_SETMASK, &before, NULL)) end(0);
    int status;
    struct rusage used;
    while (wait4(child, &status, 0, &used) < 0) {
        if (errno != EINTR) {
            end(0);
            fail("wait4");
        }
    }
    alarm(0);
    kill(-child, SIGKILL); // what it left behind; mostly there is nothing
    FILE *f = fopen(argv[4], "wx");
    if (!f) fail(argv[4]);
    // Linux gives units of 1,024 bytes.
    fprintf(f, "%d", WIFSIGNALED(status) ? 128 + WTERMSIG(status) : WEXITSTATUS(status));
    if (kept) fprintf(f, " %lld", (long long)used.ru_maxrss * 1024);
    fprintf(f, "\n");
    if (fclose(f)) fail(argv[4]);
}
