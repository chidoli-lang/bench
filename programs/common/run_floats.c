// Gives a program the inputs of workloads/floats.txt and compares its first frame with the
// results there, all bits. programs/floats.sh puts this file in the place of run_check.c.
// FLOATS_WORKLOAD is the workload and FLOATS_RUN the number of the run: it moves the inputs
// on by 3, so that each comes to each of the last particles, which a program does one by one.
#include "run.h"
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { MOST = 200, PAIRS = 13, OBJECTS = 160000, BATCH = 40000 };
struct Particle {
    char name[40];
    uint32_t start[4], end[2];
    int hit;
};
struct Sum {
    char name[40];
    uint64_t result;
    uint32_t terms[PAIRS][2];
};
static struct Particle particles[MOST];
static struct Sum sums[MOST];
static int64_t particle_count, sum_count, run, count, asked, position, frames;
static int64_t order[OBJECTS], turn[BATCH], place[OBJECTS], turned[BATCH], removed_hp;
static int64_t base; // of the numbers `hp` of new objects
static int sums_compared;
static enum { COLUMNS, LANES, SPAWN } workload;
static const char *const fields[4] = {"x", "y", "vx", "vy"};

static void fail(const char *what) {
    printf("%s\n", what);
    fflush(stdout);
    exit(1);
}
#include "check_floats.h"

static int64_t environment(const char *name) {
    const char *text = getenv(name);
    char *end;
    if (!text || !*text) fail("a variable of programs/floats.sh is missing");
    int64_t v = strtoll(text, &end, 10);
    if (*end || v < 0) fail("a variable of programs/floats.sh is no number");
    return v;
}
static void shuffle(int64_t *list, int64_t n, int64_t *rng) {
    for (int64_t s = n - 1; s > 0; s--) {
        *rng = (*rng * 1103515245 + 12345) % 2147483647;
        int64_t j = *rng % (s + 1), kept = list[s];
        list[s] = list[j];
        list[j] = kept;
    }
}
static void read_inputs(void) {
    FILE *f = fopen("workloads/floats.txt", "r");
    char kind[40], line[1000];
    int64_t end[2] = {-1, -1};
    if (!f) fail("no workloads/floats.txt");
    while (fscanf(f, "%39s", kind) == 1) {
        if (kind[0] == '#') {
            if (!fgets(line, sizeof line, f)) fail("a wrong line");
        } else if (!strcmp(kind, "particle") && particle_count < MOST) {
            struct Particle *p = &particles[particle_count++];
            if (fscanf(f, "%39s %" SCNx32 " %" SCNx32 " %" SCNx32 " %" SCNx32 " %" SCNx32 " %" SCNx32 " %d", p->name, &p->start[0], &p->start[1], &p->start[2], &p->start[3], &p->end[0], &p->end[1], &p->hit) != 8) fail("a wrong line of a particle");
        } else if (!strcmp(kind, "sum") && sum_count < MOST) {
            struct Sum *s = &sums[sum_count++];
            if (fscanf(f, "%39s %" SCNx64, s->name, &s->result) != 2) fail("a wrong line of a sum");
            for (int i = 0; i < PAIRS; i++) {
                if (fscanf(f, "%" SCNx32 " %" SCNx32, &s->terms[i][0], &s->terms[i][1]) != 2) fail("a wrong line of a sum");
            }
        } else if (!strcmp(kind, "end")) {
            if (fscanf(f, "%" SCNd64 " %" SCNd64, &end[0], &end[1]) != 2 || fscanf(f, "%39s", kind) != EOF) fail("a wrong end");
        } else {
            fail("a wrong line");
        }
    }
    if (ferror(f) || fclose(f) || end[0] != particle_count || end[1] != sum_count) fail("inputs are missing");
    // See the end of reference/floats.c.
    if (particle_count % 2 == 0 || particle_count % 3 == 0 || sum_count == 0) fail("another number of inputs");
}
int64_t bench_bias(void) {
    check_floats();
    const char *name = getenv("FLOATS_WORKLOAD");
    if (!name) fail("no FLOATS_WORKLOAD");
    if (!strcmp(name, "particles_columns")) workload = COLUMNS, count = 1000000;
    else if (!strcmp(name, "particles_lanes")) workload = LANES, count = 500003;
    else if (!strcmp(name, "spawn")) workload = SPAWN, count = OBJECTS;
    else fail("another workload");
    run = environment("FLOATS_RUN");
    read_inputs();
    if (workload == SPAWN) {
        int64_t rng = 987654321;
        for (int64_t i = 0; i < OBJECTS; i++) order[i] = i;
        for (int64_t k = 0; k < BATCH; k++) turn[k] = k;
        shuffle(order, OBJECTS, &rng);
        shuffle(turn, BATCH, &rng);
        for (int64_t k = 0; k < OBJECTS; k++) place[order[k]] = k;
        for (int64_t k = 0; k < BATCH; k++) turned[turn[k]] = k, removed_hp += order[k] % 50 + 10;
        base = removed_hp % 100 + 10;
    }
    return 0;
}
static const struct Particle *input(int64_t i) { return &particles[(i + 3 * run) % particle_count]; }

// In the place of what the first state computes. Field 0 is x, then y, vx and vy.
float bench_input(int64_t field, int64_t i) {
    if (field != asked % 4 && workload != SPAWN) fail("another order of the fields");
    if (field < 0 || field > 3 || i != asked / 4) fail("another order of the particles");
    asked++;
    uint32_t b = input(i)->start[field];
    // The objects that the first frame removes and adds up.
    if (workload == SPAWN && place[i] < BATCH) b = field < 2 ? sums[run % sum_count].terms[place[i] % PAIRS][field] : 0;
    float v;
    memcpy(&v, &b, 4);
    return v;
}
void bench_start(int64_t number) {
    check_floats();
    if (number != frames) fail("a wrong number of a frame");
    if (asked != 4 * count) fail("not all inputs were asked for");
    if (frames == 0) return;
    int64_t values = workload == COLUMNS ? 7 * count : workload == LANES ? 4 * count : 2 + 5 * count;
    if (position != values || sums_compared != (workload == SPAWN)) fail("values are missing");
    printf("same: %" PRId64 " values, %" PRId64 " particles, %" PRId64 " sums\n", position, particle_count, sum_count);
    exit(fflush(stdout) || ferror(stdout));
}
int32_t bench_stop(void) {
    check_floats();
    if (frames != 0) fail("another frame");
    frames++;
    return 1;
}
void bench_finish(void) { fail("the run did not end after a frame"); }

static void compare(const char *what, const char *name, int64_t i, uint64_t got, uint64_t want) {
    if (got == want) return;
    printf("%s of %" PRId64 " (%s): %" PRIx64 " and must be %" PRIx64 "\n", what, i, name, got, want);
    fail("differs");
}
static uint32_t bits(float v) {
    uint32_t b;
    memcpy(&b, &v, 4);
    return b;
}
// Which field of which particle the next value must be.
static int64_t next_field(int64_t *i) {
    int64_t each = workload == COLUMNS ? 7 : workload == LANES ? 4 : 5, at = position - (workload == SPAWN ? 2 : 0);
    position++;
    if (at < 0 || at >= each * count) fail("a value at a wrong place");
    *i = at / each;
    return at % each;
}
void bench_put_f32(float v) {
    int64_t i, field = next_field(&i);
    if (field == 4 && workload == COLUMNS) {
        compare("mass", "all", i, bits(v), bits(1));
        return;
    }
    if (field > 3) fail("a value at a wrong place");
    const struct Particle *p = input(i);
    if (workload == SPAWN && place[i] < BATCH) {
        // It was created anew. The values are the numbers of the page, in this one frame.
        static const float dt = 0.016f;
        volatile float x = (float)(i % 1000) * 0.05f, y = x * 0.5f, vx = 0.25f, vy = -0.125f, step_x = vx * dt, step_y = vy * dt, end_x = x + step_x, end_y = y + step_y;
        const float want[4] = {end_x, end_y, vx, vy};
        compare(fields[field], "created", i, bits(v), bits(want[field]));
        return;
    }
    uint32_t want = field < 2 ? p->end[field] : p->start[field];
    if (field >= 2 && workload == LANES && p->hit) want ^= UINT32_C(0x80000000);
    compare(fields[field], p->name, i, bits(v), want);
}
void bench_put_f64(double v) {
    uint64_t b;
    memcpy(&b, &v, 8);
    if (workload != SPAWN || position++ != 1) fail("a value at a wrong place");
    sums_compared++;
    compare("the sum", sums[run % sum_count].name, 0, b, sums[run % sum_count].result);
}
void bench_put_i64(int64_t v) {
    if (workload == SPAWN && position == 0) {
        position++;
        compare("removed_hp", "all", 0, (uint64_t)v, (uint64_t)removed_hp);
        return;
    }
    int64_t i, field = next_field(&i), want;
    if (workload == COLUMNS && field >= 5) want = field == 5 ? i % 4 : i;
    else if (workload == SPAWN && field == 4) want = 1 + (place[i] < BATCH ? base + turned[place[i]] % 17 : i % 50 + 10);
    else fail("a value at a wrong place"), want = 0;
    compare("a whole number", "all", i, (uint64_t)v, (uint64_t)want);
}
