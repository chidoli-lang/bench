// Reads what `orders_N states LIST 1 M` writes and compares it with the output of
// `replay` for the same list: arguments SIZE and the file of replay, the states on
// the standard input. It works out each digest itself from the complete state.
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

static int64_t values[3 * 4096];

static int read_values(int64_t *v, int64_t n) {
    static unsigned char b[8 * 3 * 4096];
    if (fread(b, 8, (size_t)n, stdin) != (size_t)n) return 0;
    for (int64_t i = 0; i < n; i++) {
        uint64_t u = 0;
        for (int k = 7; k >= 0; k--) u = u << 8 | b[8 * i + k];
        v[i] = (int64_t)u;
    }
    return 1;
}

int main(int argc, char **argv) {
    int64_t size = argc == 3 ? atoll(argv[1]) : 0, count = 0, want[7], head[6];
    FILE *f = argc == 3 ? fopen(argv[2], "r") : NULL;
    if (!f || (size != 64 && size != 4096)) return 2;
    uint64_t want_digest;
    int got;
    while ((got = fscanf(f, "%" SCNd64 " %" SCNd64 " %" SCNd64 " %" SCNd64 " %" SCNd64 " %" SCNd64 " %" SCNd64 " %" SCNu64, &want[0], &want[1],
                  &want[2], &want[3], &want[4], &want[5], &want[6], &want_digest)) == 8) {
        const char *error = NULL;
        count++;
        if (want[0] != count) {
            printf("replay: message %" PRId64 " stands in the place of %" PRId64 "\n", want[0], count);
            return 1;
        }
        if (!read_values(head, 6) || head[4] < 0 || head[4] > size || !read_values(values, 3 * head[4])) {
            printf("message %" PRId64 ": the state is missing or cut off\n", count);
            return 1;
        }
        uint64_t d = UINT64_C(14695981039346656037);
        for (int i = 1; i < 6; i++) d = (d ^ (uint64_t)head[i]) * UINT64_C(1099511628211);
        for (int64_t i = 0; i < 3 * head[4]; i++) d = (d ^ (uint64_t)values[i]) * UINT64_C(1099511628211);
        for (int i = 0; i < 6; i++) {
            if (head[i] != want[i + 1]) error = "a value differs";
        }
        for (int64_t i = 1; i < head[4]; i++) {
            if (values[3 * i] <= values[3 * (i - 1)]) error = "the numbers do not rise";
        }
        if (head[4] + head[5] != size) error = "the room is wrong";
        if (d != want_digest) error = "the digest differs";
        if (error) {
            printf("message %" PRId64 ": %s\n", count, error);
            return 1;
        }
    }
    if (got != EOF || ferror(f)) {
        printf("replay: the line after message %" PRId64 " is not complete\n", count);
        return 1;
    }
    if (getchar() != EOF || ferror(stdin)) {
        printf("more states than messages, or an error\n");
        return 1;
    }
    printf("%" PRId64 "\n", count);
    return 0;
}
