// start.c for the Mac:
//   start SCRIPT any SECONDS OUTPUT END PROGRAM
// It does the same, but this system lets nobody bind a program to a core, so the second word is always "any".
// Instead it writes to the file END.cores where the program ran, by what the system counted for it: the nanoseconds
// on any core and those on the fast cores, and the cycles on any core and on the fast cores, or "- - - -" if the system does not count them.
// The program is killed with all processes of its group after SECONDS, when start gets a signal, and when the
// process that called start or SCRIPT is gone. If start itself is killed at once, the program goes on to its end.
#include <errno.h>
#include <fcntl.h>
#include <libproc.h>
#include <mach/mach_time.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/event.h>
#include <sys/resource.h>
#include <sys/wait.h>
#include <unistd.h>

static _Noreturn void fail(const char *what) {
    perror(what);
    _exit(127);
}
static _Noreturn void give_up(pid_t child, const char *what) {
    int error = errno;
    kill(-child, SIGKILL), kill(child, SIGKILL);
    errno = error;
    fail(what);
}

int main(int argc, char **argv) {
    char *end_script, *end_seconds, cores[4096];
    long script = argc == 7 ? strtol(argv[1], &end_script, 10) : 0;
    long seconds = argc == 7 ? strtol(argv[3], &end_seconds, 10) : 0;
    if (script < 2 || script > INT32_MAX || *end_script || strcmp(argv[2], "any") || seconds < 1 || seconds > 86400 || *end_seconds ||
        snprintf(cores, sizeof cores, "%s.cores", argv[5]) >= (int)sizeof cores) {
        fputs("use: start SCRIPT any SECONDS OUTPUT END PROGRAM\n", stderr);
        return 2;
    }
    int kept = strcmp(argv[4], "-") != 0;
    const int signals[] = {SIGTERM, SIGINT, SIGHUP};
    sigset_t ours, before;
    sigemptyset(&ours);
    for (int i = 0; i < 3; i++) sigaddset(&ours, signals[i]);
    if (sigprocmask(SIG_BLOCK, &ours, &before)) fail("signals");
    pid_t parent = getppid(), child = fork();
    if (child < 0) fail("fork");
    if (!child) {
        if (setpgid(0, 0) || sigprocmask(SIG_SETMASK, &before, NULL)) fail("child");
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

    // One event ends the wait: the program ended, or it must be killed.
    int queue = kqueue();
    if (queue < 0) give_up(child, "kqueue");
    struct kevent e;
    EV_SET(&e, (uintptr_t)child, EVFILT_PROC, EV_ADD, NOTE_EXIT, 0, NULL);
    // A program that has ended already cannot be watched, but it is still there to be waited for.
    int ended = kevent(queue, &e, 1, NULL, 0, NULL) != 0;
    if (ended && errno != ESRCH) give_up(child, "kevent");
    for (int i = 0; i < 3; i++) {
        EV_SET(&e, (uintptr_t)signals[i], EVFILT_SIGNAL, EV_ADD, 0, 0, NULL);
        if (kevent(queue, &e, 1, NULL, 0, NULL)) give_up(child, "kevent");
    }
    EV_SET(&e, 1, EVFILT_TIMER, EV_ADD | EV_ONESHOT, NOTE_SECONDS, seconds, NULL);
    if (kevent(queue, &e, 1, NULL, 0, NULL)) give_up(child, "kevent");
    // One that is gone cannot be watched either.
    const pid_t watched[] = {(pid_t)script, parent};
    int gone = 0;
    for (int i = 0; i < 2; i++) {
        EV_SET(&e, (uintptr_t)watched[i], EVFILT_PROC, EV_ADD, NOTE_EXIT, 0, NULL);
        if (kevent(queue, &e, 1, NULL, 0, NULL)) gone = 1;
    }
    sigset_t waiting; // a signal from before the queue was there
    if (getppid() != parent || sigpending(&waiting)) gone = 1;
    for (int i = 0; i < 3 && !gone; i++) gone = sigismember(&waiting, signals[i]);
    if (!ended && !gone) {
        while (kevent(queue, NULL, 0, &e, 1, NULL) < 0) {
            if (errno != EINTR) give_up(child, "kevent");
        }
        ended = e.filter == EVFILT_PROC && e.ident == (uintptr_t)child;
    }
    if (!ended) kill(-child, SIGKILL), kill(child, SIGKILL);

    // What the system counted is there until the program is waited for.
    siginfo_t info;
    struct rusage_info_v6 counted;
    struct rusage used;
    mach_timebase_info_data_t unit;
    int status;
    while (waitid(P_PID, (id_t)child, &info, WEXITED | WNOWAIT)) {
        if (errno != EINTR) give_up(child, "waitid");
    }
    // What the program left behind in its group. Mostly there is nothing. As long as the program is not waited for, no
    // other group can get its number. When only the program is left, which has ended, the answer is EPERM: there is nothing to
    // kill. A process of the group that belongs to another user would give the same, but no program here can start one.
    for (int i = 0; !kill(-child, SIGKILL); i++) {
        if (i == 1000) {
            fputs("start: a process of the program does not end\n", stderr);
            return 125;
        }
        usleep(1000);
    }
    if (errno != EPERM && errno != ESRCH) fail("the processes of the program");
    int known = !proc_pid_rusage(child, RUSAGE_INFO_V6, (rusage_info_t *)&counted) && !mach_timebase_info(&unit);
    while (wait4(child, &status, 0, &used) < 0) {
        if (errno != EINTR) give_up(child, "wait4");
    }
    // One that was to be killed counts as killed, even if it ended by itself just before.
    int code = !ended ? 128 + SIGKILL : WIFSIGNALED(status) ? 128 + WTERMSIG(status) : WEXITSTATUS(status);
    if (!kept) return code;
    FILE *f = fopen(cores, "wx");
    if (!f) fail(cores);
    // In a virtual machine the system counts no cycles and no fast cores. A program that ran has some.
    if (known && counted.ri_cycles) {
        double ns = (double)unit.numer / unit.denom;
        fprintf(f, "%.0f %.0f %llu %llu\n", (double)(counted.ri_user_time + counted.ri_system_time) * ns,
                (double)(counted.ri_user_ptime + counted.ri_system_ptime) * ns, (unsigned long long)counted.ri_cycles, (unsigned long long)counted.ri_pcycles);
    } else {
        fputs("- - - -\n", f);
    }
    if (fclose(f)) fail(cores);
    f = fopen(argv[5], "wx");
    if (!f) fail(argv[5]);
    // The Mac gives bytes.
    fprintf(f, "%d %lld\n", code, (long long)used.ru_maxrss);
    if (fclose(f)) fail(argv[5]);
}
