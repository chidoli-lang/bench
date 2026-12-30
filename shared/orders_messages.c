#include "orders_messages.h"
#include <stdlib.h>
#include <string.h>

// The generator keeps its own list of the open orders, so that it knows which
// messages are right. A wrong message leaves this list as it was.
struct Open {
    int64_t number, price, amount;
};
struct Orders {
    int64_t capacity, low, count, next, rng, hold, up;
    struct Open *open, *saved;
};

static int64_t draw(struct Orders *o, int64_t n) { // 0 to n - 1
    o->rng = (o->rng * 1103515245 + 12345) % 2147483647;
    return o->rng / 8 % n;
}

struct Orders *orders_open(int64_t capacity, int64_t bias) {
    if (capacity != 64 && capacity != 4096) return NULL;
    // Above it the first step of rng overflows, and below 0 the numbers can be negative.
    if (bias < 0 || bias > 8165336179) return NULL;
    struct Orders *o = calloc(1, sizeof *o);
    if (!o) return NULL;
    o->open = calloc((size_t)capacity, sizeof *o->open);
    o->saved = calloc((size_t)capacity, sizeof *o->saved);
    if (!o->open || !o->saved) {
        orders_close(o);
        return NULL;
    }
    o->capacity = capacity;
    o->low = capacity - (capacity / 4 < 128 ? capacity / 4 : 128);
    o->next = 1;
    o->rng = 192837465 + bias;
    o->up = 1;
    return o;
}

static struct Message add(struct Orders *o) {
    struct Open p = {o->next, 0, 0};
    p.amount = 100 + draw(o, 1000);
    p.price = 90 + draw(o, 21);
    // Numbers grow in uneven steps, as when several books share one counter.
    o->next += 1 + draw(o, 7);
    o->open[o->count++] = p;
    return (struct Message){ORDERS_ADD, p.number, p.price, p.amount};
}

static void close_at(struct Orders *o, int64_t i) { o->open[i] = o->open[--o->count]; }

// Takes from a random open order, all of it if `whole` or if only 1 is left.
static struct Part take(struct Orders *o, int whole) {
    int64_t i = draw(o, o->count);
    struct Open *p = &o->open[i];
    struct Part out = {p->number, p->amount};
    if (whole || p->amount < 2) {
        close_at(o, i);
        return out;
    }
    int64_t most = p->amount - 1 < 50 ? p->amount - 1 : 50;
    out.amount = 1 + draw(o, most);
    p->amount -= out.amount;
    return out;
}

static struct Part bad_part(struct Orders *o, int64_t kind) {
    if (kind == 0) return (struct Part){o->next + draw(o, 100), 1}; // never added
    struct Open p = o->open[draw(o, o->count)];
    if (kind == 1) return (struct Part){p.number, p.amount + 1 + draw(o, 100)}; // too much
    if (kind == 2) return (struct Part){p.number, 1000000000000000000}; // times the price it does not fit
    return (struct Part){p.number, INT64_MAX / p.price}; // it fits, but not with the cash
}

static struct Message fill(struct Part p) { return (struct Message){ORDERS_FILL, p.number, 0, p.amount}; }

static struct Message basket(struct Orders *o, struct Part *parts, int64_t *used, int wrong) {
    int64_t n = 2 + draw(o, ORDERS_PARTS_MAX - 1), bad = wrong ? draw(o, n) : n, first = *used;
    int64_t count = o->count;
    if (wrong) memcpy(o->saved, o->open, (size_t)count * sizeof *o->open);
    for (int64_t i = 0; i < n; i++) {
        parts[(*used)++] = i == bad ? bad_part(o, draw(o, 4)) : take(o, wrong && draw(o, 4) == 0);
    }
    if (wrong) {
        memcpy(o->open, o->saved, (size_t)count * sizeof *o->open);
        o->count = count;
    }
    return (struct Message){ORDERS_BASKET, first, 0, n};
}

static struct Message wrong(struct Orders *o, struct Part *parts, int64_t *used) {
    switch (draw(o, 7)) {
    case 0: // a number that is there already
        return (struct Message){ORDERS_ADD, o->open[draw(o, o->count)].number, 100, 100};
    case 1: // more orders than fit; if there is room, one that is not there
        if (o->count == o->capacity) return (struct Message){ORDERS_ADD, o->next, 100, 100};
        return (struct Message){ORDERS_CANCEL, o->next + draw(o, 100), 0, 0};
    case 2: return fill(bad_part(o, 0));
    case 3: return fill(bad_part(o, 1));
    case 4: return fill(bad_part(o, 2));
    case 5: return fill(bad_part(o, 3));
    default: return basket(o, parts, used, 1);
    }
}

static struct Message cancel(struct Orders *o) {
    int64_t i = draw(o, o->count), number = o->open[i].number;
    close_at(o, i);
    return (struct Message){ORDERS_CANCEL, number, 0, 0};
}

void orders_frame(struct Orders *o, struct Message *messages, struct Part *parts) {
    int64_t used = 0;
    for (int64_t i = 0; i < ORDERS_MESSAGES; i++) {
        // The book fills up, stays full for about 50 messages, and empties to `low`.
        if (o->up && o->count == o->capacity) {
            o->up = 0;
            o->hold = 50;
        } else if (!o->up && o->hold == 0 && o->count <= o->low) {
            o->up = 1;
        }
        if (o->hold > 0) o->hold--;
        // At the start there are too few orders for anything but adding.
        if (o->count < 16) {
            messages[i] = add(o);
        } else if (draw(o, 5) == 0) {
            messages[i] = wrong(o, parts, &used);
        } else {
            int64_t r = draw(o, 8);
            if (r < 2) messages[i] = fill(take(o, 0));
            else if (r == 2) messages[i] = basket(o, parts, &used, 0);
            else if (o->hold > 0) messages[i] = fill(take(o, 0));
            else if (o->up) messages[i] = r == 3 ? cancel(o) : add(o);
            else messages[i] = r == 3 && o->count < o->capacity ? add(o) : r < 6 ? cancel(o) : fill(take(o, 1));
        }
    }
}

int64_t orders_count(const struct Orders *o) { return o->count; }
int64_t orders_number(const struct Orders *o, int64_t i) { return o->open[i].number; }
void orders_close(struct Orders *o) {
    free(o->open);
    free(o->saved);
    free(o);
}
