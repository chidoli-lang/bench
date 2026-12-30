// In place of shared/bias.c, for tests only: bias is the number in BENCH_BIAS.
#include "../../shared/bias.h"
#include <errno.h>
#include <stdlib.h>

int64_t bench_bias(void) {
    const char *s = getenv("BENCH_BIAS");
    char *end;
    errno = 0;
    long long v = s ? strtoll(s, &end, 10) : 0;
    if (!s || end == s || *end || errno) abort();
    return v;
}
