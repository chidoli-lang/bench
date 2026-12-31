// Counted as: pools and maps
// A map from the number of an order to the order, with room for a fixed number of them.
// The orders lie side by side; the last one moves to the place of a removed one. A table
// with at least twice as many places as orders holds the number of each row plus 1, or 0.
// An order is looked for from the place that the highest bits of its hash value give,
// one place after the other.
#ifndef TABLE_H
#define TABLE_H
#include "../common/checks.h"
#include <stdbool.h>

// Counted as: task
struct Order {
    int64_t number, price, amount;
};
// Counted as: pools and maps
struct Table {
    uint32_t *places;
    struct Order *orders;
    int64_t len, room;
    uint32_t mask; // the number of places - 1
    int shift;     // 64 - its bits
};

static struct Table table_new(int64_t room) {
    // Counted as: checks
    if (room < 1 || room > INT32_MAX / 2) {
        fprintf(stderr, "no map with this room\n");
        abort();
    }
    // Counted as: pools and maps
    int bits = 32 - __builtin_clz((uint32_t)(2 * room - 1));
    struct Table t = {.room = room, .mask = (UINT32_C(1) << bits) - 1, .shift = 64 - bits};
    t.places = calloc((size_t)t.mask + 1, sizeof *t.places);
    t.orders = malloc((size_t)room * sizeof *t.orders);
    if (!t.places || !t.orders) abort();
    return t;
}

static void table_free(struct Table *t) {
    free(t->places);
    free(t->orders);
}

// Where the search for a number begins: 2^64 divided by the golden ratio spreads numbers
// that follow each other. The product wraps on purpose.
static inline uint32_t table_home(const struct Table *t, int64_t number) {
    return (uint32_t)((uint64_t)number * UINT64_C(0x9E3779B97F4A7C15) >> t->shift);
}

// The place of the number, or the free one where it would go. The mask keeps every place
// inside, and the numbers of rows in the table are below len.
static inline uint32_t table_place(const struct Table *t, int64_t number) {
    uint32_t place = table_home(t, number);
    while (t->places[place] != 0 && t->orders[t->places[place] - 1].number != number) place = (place + 1) & t->mask;
    return place;
}

// The order, or NULL if it is not there. It stays where it is until one is removed.
static inline struct Order *table_find(const struct Table *t, int64_t number) {
    uint32_t row = t->places[table_place(t, number)];
    return row == 0 ? NULL : &t->orders[row - 1];
}

// Adds an order whose number is not there, at the free place where table_place ended.
static inline void table_add(struct Table *t, uint32_t place, struct Order o) {
    // Counted as: checks
    if (t->len == t->room) {
        fprintf(stderr, "the map is full\n");
        abort();
    }
    // Counted as: pools and maps
    t->orders[t->len] = o;
    t->places[place] = (uint32_t)++t->len;
}

// Copies the order to *removed. False if it was not there.
static inline bool table_remove(struct Table *t, int64_t number, struct Order *removed) {
    uint32_t hole = table_place(t, number), entry = t->places[hole];
    if (entry == 0) return false;
    uint32_t row = entry - 1, last = (uint32_t)--t->len;
    *removed = t->orders[row];
    // Close the hole: a number moves there if its search would come across it. The
    // distances wrap on purpose, since a search goes on at the first place after the last.
    for (uint32_t place = (hole + 1) & t->mask; t->places[place] != 0; place = (place + 1) & t->mask) {
        uint32_t home = table_home(t, t->orders[t->places[place] - 1].number);
        if (((hole - home) & t->mask) < ((place - home) & t->mask)) {
            t->places[hole] = t->places[place];
            hole = place;
        }
    }
    t->places[hole] = 0;
    if (row != last) {
        struct Order moved = t->orders[last];
        // The number of its row finds it, without reading the orders on the way.
        uint32_t place = table_home(t, moved.number);
        while (t->places[place] != last + 1) place = (place + 1) & t->mask;
        t->places[place] = row + 1;
        t->orders[row] = moved;
    }
    return true;
}
#endif
