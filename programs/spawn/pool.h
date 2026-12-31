// Counted as: pools and maps
// A pool with room for a fixed number of objects. An object keeps its place until it
// is removed. The version of a place grows with each object put there and with each
// one removed, so it is odd while an object is there, and the handle of a removed
// object finds nothing, whoever has the place now.
#ifndef POOL_H
#define POOL_H
#include "../common/checks.h"
#include <stdbool.h>

// Counted as: task
struct Entity {
    float x, y, vx, vy;
    int64_t hp;
};
// Counted as: pools and maps
// Only pool_insert makes handles.
struct Handle {
    uint32_t place, version;
};
struct Slot {
    struct Entity object;
    uint32_t version, next_free;
};
struct Pool {
    struct Slot *slots;
    uint32_t room, used; // the places from used on never had an object
    uint32_t free;       // the first free place below used
};
#define NO_PLACE UINT32_MAX

static struct Pool pool_new(int64_t count) {
    // Counted as: checks
    if (count >= NO_PLACE) {
        fprintf(stderr, "no pool with this room\n");
        abort();
    }
    // Counted as: pools and maps
    return (struct Pool){.slots = room(count, sizeof(struct Slot)), .room = (uint32_t)count, .free = NO_PLACE};
}

static inline struct Handle pool_insert(struct Pool *p, struct Entity object) {
    uint32_t place = p->free;
    if (place != NO_PLACE) {
        p->free = p->slots[at(place, p->room)].next_free;
    } else {
        // Counted as: checks
        if (p->used == p->room) {
            fprintf(stderr, "the pool is full\n");
            abort();
        }
        // Counted as: pools and maps
        place = p->used++;
    }
    struct Slot *s = &p->slots[at(place, p->room)];
    s->object = object;
    s->version = add_u32(s->version, 1);
    return (struct Handle){place, s->version};
}

// NULL if the object was removed.
static inline struct Entity *pool_find(struct Pool *p, struct Handle h) {
    if (h.place >= p->used || p->slots[h.place].version != h.version) return NULL;
    return &p->slots[h.place].object;
}

// Copies the object to *removed. False if it was removed before.
static inline bool pool_remove(struct Pool *p, struct Handle h, struct Entity *removed) {
    struct Entity *e = pool_find(p, h);
    if (!e) return false;
    *removed = *e;
    struct Slot *s = &p->slots[h.place];
    s->version = add_u32(s->version, 1);
    s->next_free = p->free;
    p->free = h.place;
    return true;
}

// The object at a place below used, or NULL if there is none.
static inline struct Entity *pool_at(struct Pool *p, uint32_t place) {
    struct Slot *s = &p->slots[at(place, p->room)];
    return s->version % 2 == 1 ? &s->object : NULL;
}
#endif
