// What a test of a guarantee gets from outside, so that no compiler knows it: which case,
// and the number that it is about. See programs/guarantees.txt.
#include "guarantee.h"
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/resource.h>

static int64_t number(const char *name) {
    const char *s = getenv(name);
    char *end = NULL;
    int64_t v = s ? strtoll(s, &end, 10) : 0;
    if (!s || end == s || *end) {
        fprintf(stderr, "%s is not a number\n", name);
        _Exit(2);
    }
    return v;
}
int32_t guarantee_case(void) { return (int32_t)number("GUARANTEE_CASE"); }
int64_t guarantee_value(void) {
    // Most runs end with a stop. One byte is the limit with which Linux writes no image of the
    // memory and calls no program for it, which takes far longer than the run.
    setrlimit(RLIMIT_CORE, &(struct rlimit){1, 1});
    return number("GUARANTEE_VALUE");
}
void guarantee_use(const void *p) { (void)p; }
void guarantee_answer(int64_t v) {
    printf("%" PRId64 "\n", v);
    fflush(stdout);
}
