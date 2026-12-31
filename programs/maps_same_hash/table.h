// Counted as: pools and maps
// A map from i32 to i64 with room for a fixed number of keys, made after the one of
// Chidoli. The keys and the values lie in rows side by side; the last row moves to the
// place of a removed one. A table with at least twice as many places as rows holds the
// number of each row plus 1, or 0. A key is looked for from the place that the highest
// bits of its hash value give, one place after the other.
#ifndef TABLE_H
#define TABLE_H
#include "../common/checks.h"
#include <stdbool.h>

struct Table {
    uint32_t *places;
    int32_t *keys;
    int64_t *values;
    int64_t len, room;
    uint32_t mask; // the number of places - 1
    int shift;     // 32 - its bits
};

static struct Table table_new(int64_t room) {
    // Counted as: checks
    if (room < 1 || room > INT32_MAX / 2) {
        fprintf(stderr, "no map with this room\n");
        abort();
    }
    // Counted as: pools and maps
    int shift = __builtin_clz((uint32_t)(2 * room - 1));
    struct Table t = {.room = room, .mask = UINT32_MAX >> shift, .shift = shift};
    t.places = calloc((size_t)t.mask + 1, sizeof *t.places);
    t.keys = malloc((size_t)room * sizeof *t.keys);
    t.values = malloc((size_t)room * sizeof *t.values);
    if (!t.places || !t.keys || !t.values) abort();
    return t;
}

static void table_free(struct Table *t) {
    free(t->places);
    free(t->keys);
    free(t->values);
}

// The hash function of the second table (workloads/maps.md): h.
static inline uint32_t table_hash(int32_t key) {
    uint32_t k = (uint32_t)key;
    return (k ^ 0x83348E50u) * (k ^ 0xEA583743u);
}

// The place of the key, or the free one where it would go. The mask keeps every place
// inside, and the numbers of rows in the table are below len.
static inline uint32_t table_place(const struct Table *t, int32_t key) {
    uint32_t place = table_hash(key) >> t->shift;
    while (t->places[place] != 0 && t->keys[t->places[place] - 1] != key) place = (place + 1) & t->mask;
    return place;
}

// The value of the key, or NULL if it is not there.
static inline int64_t *table_find(const struct Table *t, int32_t key) {
    uint32_t row = t->places[table_place(t, key)];
    return row == 0 ? NULL : &t->values[row - 1];
}

// Gives the key a value, also if it was there.
static inline void table_put(struct Table *t, int32_t key, int64_t value) {
    uint32_t place = table_place(t, key), row = t->places[place];
    if (row == 0) {
        // Counted as: checks
        if (t->len == t->room) {
            fprintf(stderr, "the map is full\n");
            abort();
        }
        // Counted as: pools and maps
        t->keys[t->len] = key;
        row = (uint32_t)++t->len;
        t->places[place] = row;
    }
    t->values[row - 1] = value;
}

// Copies the value to *removed. False if the key was not there.
static inline bool table_remove(struct Table *t, int32_t key, int64_t *removed) {
    uint32_t hole = table_place(t, key), entry = t->places[hole];
    if (entry == 0) return false;
    uint32_t row = entry - 1, last = (uint32_t)--t->len;
    *removed = t->values[row];
    // Close the hole: a key moves there if its search would come across it.
    for (uint32_t place = (hole + 1) & t->mask; t->places[place] != 0; place = (place + 1) & t->mask) {
        uint32_t home = table_hash(t->keys[t->places[place] - 1]) >> t->shift;
        if (((hole - home) & t->mask) < ((place - home) & t->mask)) {
            t->places[hole] = t->places[place];
            hole = place;
        }
    }
    t->places[hole] = 0;
    if (row != last) {
        int32_t moved = t->keys[last];
        // The number of its row finds it, without reading the keys on the way.
        uint32_t place = table_hash(moved) >> t->shift;
        while (t->places[place] != last + 1) place = (place + 1) & t->mask;
        t->places[place] = row + 1;
        t->keys[row] = moved;
        t->values[row] = t->values[last];
    }
    return true;
}
#endif
