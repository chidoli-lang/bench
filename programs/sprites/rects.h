// A list of rectangles with room for a fixed number, since C has no list. With checks a
// rectangle too many stops the program.
#ifndef RECTS_H
#define RECTS_H
#include "../../shared/sprites_draw.h"
#include "../common/checks.h"

struct Rects {
    struct Rect *items;
    int64_t count, room;
};

static inline struct Rects rects_new(int64_t room) {
    if (room <= 0) abort();
    struct Rects list = {.items = calloc((size_t)room, sizeof *list.items), .room = room};
    if (!list.items) abort();
    return list;
}
static inline void rects_clear(struct Rects *list) { list->count = 0; }
static inline void rects_append(struct Rects *list, struct Rect r) {
    list->items[at(list->count, list->room)] = r;
    list->count = add(list->count, 1);
}
#endif
