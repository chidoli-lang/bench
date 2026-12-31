// Runs one program for a measurement and writes how it ended:
//   start SCRIPT CORE SECONDS OUTPUT END PROGRAM
// The program is bound to CORE, gets an empty environment and no input, and writes to OUTPUT, which
// must not exist. END gets one line: its status, or 128 and the number of the signal that ended it,
// and its largest resident memory in bytes. The status of start is then 0. With - for OUTPUT and END
// the program writes where start does, and the status of start is that of the program: that is for a
// rehearsal, which keeps no figures.
// The program is killed with all processes of its group after SECONDS, when start gets a signal, and
// when the process that called start or SCRIPT, a process too, is gone. What it left behind is
// killed too; if something is left after that, start ends with an error.
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <sched.h>
#include <signal.h>
#include <stdint.h>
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
// Has this process killed when its parent ends, also if PROCESS is gone already.
static int with(pid_t process, int signal) { return !prctl(PR_SET_PDEATHSIG, signal) && !kill(process, 0); }
static _Noreturn void fail(const char *what) {
    perror(what);
    _exit(127);
}

int main(int argc, char **argv) {
    pid_t self = getpid();
    char *end_script, *end_core, *end_seconds;
    long script = argc == 7 ? strtol(argv[1], &end_script, 10) : 0;
    long core = argc == 7 ? strtol(argv[2], &end_core, 10) : -1;
    long seconds = argc == 7 ? strtol(argv[3], &end_seconds, 10) : 0;
    if (script < 2 || script > INT32_MAX || *end_script || core < 0 || core >= CPU_SETSIZE || *end_core || seconds < 1 || seconds > 86400 || *end_seconds) {
        fputs("use: start SCRIPT CORE SECONDS OUTPUT END PROGRAM\n", stderr);
        return 2;
    }
    int kept = strcmp(argv[4], "-") != 0;
    // No signal comes before the handlers know the program.
    sigset_t ours, before;
    sigemptyset(&ours);
    sigaddset(&ours, SIGALRM), sigaddset(&ours, SIGTERM), sigaddset(&ours, SIGINT), sigaddset(&ours, SIGHUP);
    if (sigprocmask(SIG_BLOCK, &ours, &before) || prctl(PR_SET_CHILD_SUBREAPER, 1)) fail("signals");
    child = fork();
    if (child < 0) fail("fork");
    if (!child) {
        if (setpgid(0, 0) || !with(self, SIGKILL) || sigprocmask(SIG_SETMASK, &before, NULL)) fail("parent");
        cpu_set_t set;
        CPU_ZERO(&set);
        CPU_SET((size_t)core, &set);
        if (sched_setaffinity(0, sizeof set, &set)) fail("core");
        int in = open("/dev/null", O_RDONLY), out = kept ? open(argv[4], O_WRONLY | O_CREAT | O_EXCL, 0644) : 1;
        if (in < 0 || out < 0) fail(argv[4]);
        if (dup2(in, 0) < 0 || dup2(out, 1) < 0) fail("dup2");
        if (in > 2) close(in);
        if (out > 2) close(out);
        char *const name[] = {"program", NULL}, *const nothing[] = {NULL};
        execve(argv[6], name, nothing);
        fail(argv[6]);
    }
    setpgid(child, child); // the program does it too; whichever comes first
    struct sigaction action = {.sa_handler = end};
    sigemptyset(&action.sa_mask);
    if (sigaction(SIGALRM, &action, NULL) || sigaction(SIGTERM, &action, NULL) || sigaction(SIGINT, &action, NULL) ||
        sigaction(SIGHUP, &action, NULL) || !with((pid_t)script, SIGTERM)) {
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
    int code = WIFSIGNALED(status) ? 128 + WTERMSIG(status) : WEXITSTATUS(status);
    // What the program left behind belongs to start now. Mostly there is nothing.
    kill(-child, SIGKILL);
    pid_t left;
    for (int i = 0; (left = waitpid(-1, NULL, WNOHANG)) >= 0; i++) {
        if (i == 1000) {
            fputs("start: a process of the program does not end\n", stderr);
            return 125;
        }
        if (!left) usleep(1000);
    }
    if (!kept) return code;
    FILE *f = fopen(argv[5], "wx");
    if (!f) fail(argv[5]);
    // Linux gives units of 1,024 bytes.
    fprintf(f, "%d %lld\n", code, (long long)used.ru_maxrss * 1024);
    if (fclose(f)) fail(argv[5]);
}
