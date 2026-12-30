#include "pool_steps.h"
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { ROOM = 160000, HANDLES = 900000, RANDOM = 500000, STEPS = 4000000 };

struct Step {
    int64_t value;
    int32_t handle;
    int8_t what, there; // there: whether the object must be found
};
// All steps are made before the first one, with what each must find.
static struct Step *steps;
static int64_t count, now = -1;
static int64_t values[HANDLES];
static int32_t handles; // so many were given out
static int32_t live[ROOM], where[HANDLES]; // the handles of the objects there, and where each stands, or -1
static int32_t live_count;

static void new_step(int8_t what, int32_t handle, int8_t there) {
    if (count == STEPS) exit(2);
    steps[count++] = (struct Step){handle < 0 ? live_count : values[handle], handle, what, there};
}
static void insert(void) {
    if (handles == HANDLES) exit(2);
    int32_t h = handles++;
    values[h] = 1000 + 7 * (int64_t)h;
    where[h] = live_count;
    live[live_count++] = h;
    new_step(STEP_INSERT, h, 0);
}
static void find(int32_t h) { new_step(STEP_FIND, h, where[h] >= 0); }
static void take(int32_t h) {
    new_step(STEP_REMOVE, h, where[h] >= 0);
    if (where[h] < 0) return;
    int32_t last = live[--live_count];
    live[where[h]] = last;
    where[last] = where[h];
    where[h] = -1;
}
static void all(void) { new_step(STEP_ALL, -1, 0); }

static void make_steps(void) {
    all(); // an empty pool
    for (int i = 0; i < ROOM; i++) insert();
    all();
    // Every second one goes. Its handle finds nothing, and removes nothing.
    for (int h = 0; h < ROOM; h += 2) take(h);
    for (int h = 0; h < ROOM; h++) find(h);
    for (int h = 0; h < ROOM; h += 2) take(h);
    all();
    // Others get the places. The old handles still find and remove nothing.
    for (int i = 0; i < ROOM / 2; i++) insert();
    for (int h = 0; h < handles; h++) find(h);
    for (int h = 0; h < ROOM; h += 2) take(h);
    for (int h = 0; h < handles; h++) find(h);
    all();
    while (live_count > 0) take(live[live_count / 2]);
    all();
    for (int i = 0; i < ROOM; i++) insert();
    for (int h = 0; h < handles; h++) find(h);
    all();
    // The same places again and again, more often than the 263 times of a run: once one
    // place, then 100 of them. All their old handles are tried after it.
    for (int i = 0; i < 1000; i++) {
        take(live[ROOM - 1]);
        insert();
    }
    for (int round = 0; round < 600; round++) {
        for (int i = 0; i < 100; i++) take(live[live_count - 1]);
        for (int i = 0; i < 100; i++) insert();
    }
    for (int h = 0; h < handles; h++) find(h);
    all();
    // Steps in random order: half of the handles belong to objects that are there.
    uint64_t rng = 88172645463325252;
    for (int i = 0; i < RANDOM; i++) {
        rng ^= rng << 13, rng ^= rng >> 7, rng ^= rng << 17;
        int what = (int)(rng % 8);
        uint32_t r = (uint32_t)(rng >> 32);
        int32_t h = r % 2 == 0 && live_count > 0 ? live[r / 2 % (uint32_t)live_count] : (int32_t)(r / 2 % (uint32_t)handles);
        if (what < 3 && live_count < ROOM) insert();
        else if (what < 6) take(h);
        else find(h);
        if (i % 100000 == 0) all();
    }
    for (int h = 0; h < handles; h++) find(h);
    all();
}

static uint64_t mixed(int64_t v) {
    uint64_t z = (uint64_t)v * UINT64_C(0x9E3779B97F4A7C15);
    return (z ^ (z >> 29)) * UINT64_C(0xBF58476D1CE4E5B9);
}
static int64_t objects;
static uint64_t sum, expected_sum; // over the objects of a step, and over those in the pool

static void fail(const char *what) {
    static const char *const names[] = {"the start", "insert", "find", "remove", "all"};
    struct Step s = steps[now < 0 ? 0 : now];
    printf("step %" PRId64 " (%s, handle %d): %s\n", now, names[now < 0 ? 0 : s.what], s.handle, what);
    fflush(stdout);
    _Exit(1);
}

// The test programs may call these functions in any order, also from safe Rust.
static struct Step current(void) {
    if (now < 0 || now >= count) {
        printf("a call in a wrong order\n");
        fflush(stdout);
        _Exit(1);
    }
    return steps[now];
}

int32_t step_next(void) {
    if (now < 0) {
        steps = malloc(STEPS * sizeof *steps);
        if (!steps) exit(2);
        if (getenv("POOL_FULL")) {
            for (int i = 0; i < ROOM + 1; i++) {
                if (i == ROOM) live_count = 0; // room in this list
                insert();
            }
        } else {
            make_steps();
        }
    } else {
        struct Step s = current();
        if (s.what == STEP_ALL) {
            if (objects != s.value) fail("another number of objects");
            if (sum != expected_sum) fail("other objects");
        } else {
            if (objects < s.there) fail("nothing was found");
            if (objects > s.there) fail("something was found");
            if (s.there && sum != mixed(s.value)) fail("another object was found");
            if (s.what == STEP_INSERT) expected_sum += mixed(s.value);
            if (s.what == STEP_REMOVE && s.there) expected_sum -= mixed(s.value);
        }
        if (s.what == STEP_INSERT && now == ROOM && getenv("POOL_FULL")) {
            // Status 0, since test_one.sh wants a stop.
            printf("a full pool took another object\n");
            fflush(stdout);
            _Exit(0);
        }
    }
    objects = 0;
    sum = 0;
    now++;
    if (now == count) {
        printf("same: %" PRId64 " steps\n", count);
        if (fflush(stdout) || ferror(stdout)) exit(1);
        return STEP_END;
    }
    if (now == ROOM && getenv("POOL_FULL")) {
        printf("full\n");
        fflush(stdout);
    }
    return steps[now].what;
}
int64_t step_handle(void) { return current().handle; }
int64_t step_value(void) { return current().value; }
void step_object(int64_t hp, float x, float y, float vx, float vy) {
    current();
    if (x != (float)(hp % 4096) || y != (float)(hp % 1021) || vx != (float)(hp % 509) || vy != (float)(hp % 251)) fail("an object with mixed fields");
    objects++;
    sum += mixed(hp);
}
