// See map_steps.h. MAP_TEST says which steps:
//   (none)  every operation, with keys that are there and keys that are not
//   run     every operation of the 1,050 frames of the workload, with the lists of the
//           reference program, and what that finds, lookup by lookup
//   full    one key more than the room that the program asks for, and if the map takes it
//           100,000 more, so that it must grow
//   hash    the hash value for keys of workloads/maps_hash.txt and many others
#define REFERENCE_LIBRARY
#include "../../reference/maps.c"
#include "map_steps.h"

static int64_t items[2 * COUNT]; // what the lookups of a frame find: 1 or 0, and the value
static int64_t item_count;
static void reference_value(uint64_t v) { (void)v; }
int64_t bench_bias(void) { return 0; }

enum { SPECIAL = 8, KEYS = 2 * COUNT + SPECIAL, RANDOM = 500000, STEPS = 5000000 };
static const int32_t special[SPECIAL] = {1, 2, -1, -2, INT32_MAX, INT32_MIN, 65536, 1 << 30};

struct Step {
    int64_t value, answer; // answer: the expected one; for STEP_CHANGE the sum of mixed
    int32_t key, answers;  // answers: how many there must be, or -1
    int32_t what;
};
static struct Step *steps;
static int done_all;
static int64_t count, now, done; // done: the steps of earlier parts
static int32_t keys[KEYS];
static int64_t held[KEYS]; // the value of each key that is there
static int has[KEYS];
static int32_t in[COUNT], where[KEYS]; // the numbers of the keys there, and the place of each in `in`
static int32_t in_count;
static int64_t next_value = 1000;
static int64_t answers;
static uint64_t sum;
static int64_t rooms, room_first, room_least, room_most, frees, places_free; // of STEP_ROOM and STEP_FREE

static inline void put_item(int64_t v) { items[item_count++] = v; }
static uint64_t mixed(int64_t v) {
    uint64_t z = (uint64_t)v * UINT64_C(0x9E3779B97F4A7C15);
    return (z ^ (z >> 29)) * UINT64_C(0xBF58476D1CE4E5B9);
}
static void new_step(int32_t what, int32_t key, int64_t value, int64_t there, int64_t answer) {
    if (count == STEPS) exit(2);
    steps[count++] = (struct Step){value, there ? (int64_t)mixed(answer) : 0, key, (int32_t)there, what};
}
static void find(int32_t i) { new_step(STEP_FIND, keys[i], 0, has[i], held[i]); }
static void add(int32_t i) {
    if (has[i] || in_count == COUNT) exit(2);
    has[i] = 1;
    held[i] = next_value += 7;
    where[i] = in_count;
    in[in_count++] = i;
    new_step(STEP_ADD, keys[i], held[i], 0, 0);
}
static void take(int32_t i) {
    new_step(has[i] ? STEP_REMOVE : STEP_REMOVE_MISSING, keys[i], 0, has[i], held[i]);
    if (!has[i]) return;
    has[i] = 0;
    int32_t last = in[--in_count];
    in[where[i]] = last;
    where[last] = where[i];
}
static void replace(int32_t i) {
    next_value += 7;
    new_step(has[i] ? STEP_REPLACE : STEP_REPLACE_MISSING, keys[i], next_value, has[i], held[i]);
    if (has[i]) held[i] = next_value;
}
static void change(int64_t by) {
    uint64_t all = 0;
    for (int32_t n = 0; n < in_count; n++) all += mixed(held[in[n]] += by);
    new_step(STEP_CHANGE, 0, by, in_count, 0);
    steps[count - 1].answer = (int64_t)all;
}
static void find_all(void) {
    for (int32_t i = 0; i < KEYS; i++) find(i);
}

static void operations(void) {
    find_all(); // an empty map
    take(5);
    replace(5);
    change(3);
    for (int32_t i = 0; i < COUNT; i++) add(i);
    find_all();
    change(-2);
    // The key 0 with the value 0 looks like nothing in some libraries.
    if (keys[0] != 0) exit(2);
    int64_t kept = next_value;
    next_value = -7;
    replace(0);
    take(0);
    take(0);
    find(0);
    next_value = kept;
    add(0);
    // Every second one goes; a removed key is not there and stays so.
    for (int32_t i = 0; i < COUNT; i += 2) take(i);
    find_all();
    for (int32_t i = 0; i < KEYS; i += 2) take(i);
    find_all();
    for (int32_t i = 1; i < KEYS; i += 3) replace(i);
    find_all();
    change(1);
    // Others come, also those with special bits, and the first ones come back.
    for (int32_t i = 2 * COUNT; i < KEYS; i++) add(i);
    for (int32_t i = COUNT; in_count < COUNT * 3 / 4; i++) add(i);
    for (int32_t i = COUNT - 2; in_count < COUNT; i -= 2) add(i);
    find_all();
    change(0);
    while (in_count > 0) take(in[in_count / 2]);
    find_all();
    change(5);
    for (int32_t i = COUNT; in_count < COUNT; i++) add(i);
    find_all();
    // Steps in random order: half of the keys are there.
    uint64_t rng = UINT64_C(88172645463325252);
    for (int32_t n = 0; n < RANDOM; n++) {
        rng ^= rng << 13, rng ^= rng >> 7, rng ^= rng << 17;
        uint32_t r = (uint32_t)(rng >> 32);
        int32_t i = r % 2 == 0 && in_count > 0 ? in[r / 2 % (uint32_t)in_count] : (int32_t)(r / 2 % KEYS);
        int what = (int)(rng % 8);
        if (what < 4 && !has[i] && in_count < COUNT) add(i);
        else if (what < 6) take(i);
        else if (what < 7) replace(i);
        else find(i);
        if (n % 100000 == 0) change(n % 7 - 3), find_all();
    }
    find_all();
    change(2);
    find_all(); // the sum of a change does not say which key has which value
}

static void room(void) {
    new_step(STEP_ROOM, 0, 0, -1, 0);
    new_step(STEP_FREE, 0, 0, -1, 0);
}

// One frame of the workload, from the lists and the values of the reference program.
static void frame_of_run(int64_t number) {
    static int64_t before[COUNT];
    int64_t offset = number * BATCH % COUNT, delta = number % 5 - 2;
    memcpy(before, value, sizeof before);
    item_count = 0;
    frame(number);
    if (item_count != 2 * COUNT) exit(2);
    for (int64_t n = 0; n < COUNT; n++) new_step(STEP_FIND, keys[lookup[n]], 0, items[2 * n], items[2 * n + 1]);
    for (int64_t k = 0; k < BATCH; k++) {
        int64_t i = live[(offset + BATCH + k) % COUNT];
        new_step(STEP_REPLACE, keys[i], value[i] - delta, 1, before[i]);
    }
    for (int64_t k = 0; k < BATCH; k++) {
        int64_t i = live[(offset + k) % COUNT];
        new_step(STEP_REMOVE, keys[i], 0, 1, before[i]);
    }
    for (int64_t k = 0; k < BATCH; k++) {
        int64_t i = live[(offset + turn[k]) % COUNT];
        new_step(STEP_ADD, keys[i], value[i] - delta, 0, 0);
    }
    uint64_t all = 0;
    for (int64_t i = 0; i < COUNT; i++) all += mixed(value[i]);
    new_step(STEP_CHANGE, 0, delta, COUNT, 0);
    steps[count - 1].answer = (int64_t)all;
    room();
}

static void hashes(void) {
    FILE *f = fopen("workloads/maps_hash.txt", "r");
    int32_t key;
    uint64_t h, r, form[2];
    int form_wanted = getenv("MAP_FORM") && strcmp(getenv("MAP_FORM"), "r") == 0, lines = 0;
    if (!f) exit(2);
    while (fscanf(f, "%" SCNd32 " %" SCNx64 " %" SCNx64 " %" SCNx64 " %" SCNx64, &key, &h, &r, &form[0], &form[1]) == 5) {
        new_step(STEP_HASH, key, 0, 1, (int64_t)form[form_wanted]);
        lines++;
    }
    if (!feof(f) || lines != 10 || fclose(f) != 0) exit(2);
    for (int32_t i = 0; i < KEYS; i++) {
        uint32_t k = (uint32_t)keys[i], v = (k ^ UINT32_C(0x83348E50)) * (k ^ UINT32_C(0xEA583743));
        if (form_wanted) v = v >> 24 | (v >> 8 & 0xFF00) | (v << 8 & 0xFF0000) | v << 24;
        new_step(STEP_HASH, keys[i], 0, 1, (int64_t)((uint64_t)v << 32 | v));
    }
}

static int is(const char *mode) {
    const char *m = getenv("MAP_TEST");
    return strcmp(m ? m : "", mode) == 0;
}

// The next part of the steps. 0 if there is none.
static int more(void) {
    static int64_t part;
    done += count;
    count = now = 0;
    if (part == 0) {
        steps = malloc(STEPS * sizeof *steps);
        if (!steps) exit(2);
        for (int32_t i = 0; i < 2 * COUNT; i++) keys[i] = key_of(i);
        for (int32_t i = 0; i < SPECIAL; i++) keys[2 * COUNT + i] = special[i];
        for (int32_t i = 0; i < KEYS; i++) {
            for (int32_t j = 2 * COUNT > i ? 2 * COUNT : i + 1; j < KEYS; j++) {
                if (keys[i] == keys[j]) exit(2);
            }
        }
    }
    int64_t p = part++;
    if (is("run")) {
        if (p > FRAMES + 1) return 0;
        if (p > FRAMES) { // the last state, key by key
            for (int64_t i = 0; i < COUNT; i++) new_step(STEP_FIND, keys[i], 0, 1, value[i]);
            return 1;
        }
        if (p > 0) return frame_of_run(p - 1), 1;
        setup();
        (void)state; // the last state is compared by run_check.c
        new_step(STEP_ROOM, 0, 0, -1, 0); // before the first key
        for (int64_t i = 0; i < COUNT; i++) new_step(STEP_ADD, keys[i], value[i], 0, 0);
        room();
        return 1;
    }
    if (is("full")) {
        if (p == 0) {
            new_step(STEP_ROOM, 0, 0, -1, 0);
            for (int32_t i = 0; i < COUNT; i++) add(i);
        } else if (p == 1) {
            printf("full\n");
            fflush(stdout);
            in_count = 0; // room in this list
            add(COUNT);
        } else if (p == 2) {
            printf("one more\n"); // the map took it
            fflush(stdout);
            find_all();
            for (int32_t i = COUNT + 1; i < 2 * COUNT; i++) add(i);
            find_all();
            new_step(STEP_ROOM, 0, 0, -1, 0);
        }
        return p < 3;
    }
    if (p > 0) return 0;
    if (is("hash")) hashes();
    else if (is("")) operations();
    else exit(2);
    return 1;
}

static void fail(const char *what) {
    static const char *const names[] = {"end", "find", "replace", "remove", "add", "change", "room", "hash", "free", "replace missing", "remove missing"};
    printf("step %" PRId64 " (%s, key %d): %s\n", done + now, names[steps[now].what], steps[now].key, what);
    fflush(stdout);
    _Exit(1);
}

// The test programs may call these functions in any order, also from safe Rust.
static struct Step current(void) {
    if (!steps || now >= count) {
        printf("a call in a wrong order\n");
        fflush(stdout);
        _Exit(1);
    }
    return steps[now];
}

int32_t step_next(void) {
    if (steps) {
        struct Step s = current();
        if (s.what == STEP_ROOM) {
            // A map that says how large it is must say it each time.
            if (answers > 1) fail("more than one answer");
            if (done + now > 0 && (answers == 1) != (room_first != 0)) fail("only sometimes an answer");
            rooms += answers;
        } else if (s.what == STEP_FREE) {
            if (answers > 1) fail("more than one answer");
        } else {
            if (answers < s.answers) fail("answers are missing");
            if (answers > s.answers) fail("too many answers");
            if (sum != (uint64_t)s.answer) fail("another answer");
        }
        now++;
    }
    answers = 0;
    sum = 0;
    if (now == count && !more()) {
        printf("same: %" PRId64 " steps", done);
        if (rooms) printf(", room %" PRId64 " before the first key, then %" PRId64 " times from %" PRId64 " to %" PRId64, room_first, rooms - 1, room_least, room_most);
        if (frees) printf(", %" PRId64 " times %" PRId64 " places free", frees, places_free);
        printf("\n");
        if (fflush(stdout) || ferror(stdout)) exit(1);
        done_all = 1;
        return STEP_END;
    }
    return steps[now].what;
}
int32_t step_key(void) { return done_all ? 0 : current().key; } // a program may ask before it looks at STEP_END
int64_t step_value(void) { return current().value; }
void step_answer(int64_t v) {
    int32_t what = current().what;
    answers++;
    sum += mixed(v);
    if (what == STEP_FREE) {
        if (frees++ && places_free != v) fail("another number of free places");
        places_free = v;
    }
    if (what != STEP_ROOM) return;
    if (!room_first) {
        room_first = v;
        return;
    }
    if (!room_least || v < room_least) room_least = v;
    if (v > room_most) room_most = v;
}
