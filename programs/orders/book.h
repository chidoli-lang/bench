// The book and the handling of messages, for the measured program and for its test.
#ifndef BOOK_H
#define BOOK_H
#include "../../shared/orders_messages.h"
#include "table.h"

enum { EXISTS = 1, FULL = 2, UNKNOWN = 3, TOO_LARGE = 4, TOO_MUCH = 5 };

struct Book {
    struct Table orders;
    int64_t cash, traded, accepted;
};

static struct Book book_new(void) { return (struct Book){.orders = table_new(CAPACITY)}; }

// Fills 1 to 8 parts, or none if one is wrong. The parts take from the orders at once, and
// a wrong one gives back what those before it took. An order with nothing left is not open
// any more; it goes when all parts are right, so a wrong message moves nothing.
static int64_t fill(struct Book *b, const struct Part *parts, int64_t count) {
    struct Order *from[ORDERS_PARTS_MAX];
    int64_t used_up[ORDERS_PARTS_MAX], used = 0, done = 0, cash = b->cash, total = 0, why = 0;
    for (; done < count; done++) {
        struct Part p = parts[at(done, count)];
        struct Order *o = table_find(&b->orders, p.number);
        int64_t cost;
        if (!o || o->amount == 0) why = UNKNOWN;
        else if (__builtin_mul_overflow(o->price, p.amount, &cost) || __builtin_add_overflow(cash, cost, &cash)) why = TOO_LARGE;
        else if (p.amount > o->amount) why = TOO_MUCH;
        if (why) break;
        o->amount -= p.amount;
        total = add(total, p.amount);
        from[at(done, ORDERS_PARTS_MAX)] = o;
        if (o->amount == 0) used_up[at(used++, ORDERS_PARTS_MAX)] = p.number;
    }
    if (why) {
        while (done > 0) {
            done--;
            struct Order *o = from[at(done, ORDERS_PARTS_MAX)];
            o->amount = add(o->amount, parts[at(done, count)].amount);
        }
        return why;
    }
    b->cash = cash;
    b->traded = add(b->traded, total);
    for (int64_t i = 0; i < used; i++) {
        struct Order gone;
        table_remove(&b->orders, used_up[at(i, ORDERS_PARTS_MAX)], &gone);
    }
    return mul(total, 8);
}

static int64_t change(struct Book *b, struct Message m, const struct Part *parts, int64_t parts_count) {
    struct Order o;
    uint32_t place;
    switch (m.kind) {
    case ORDERS_ADD:
        place = table_place(&b->orders, m.number);
        if (b->orders.places[place] != 0) return EXISTS;
        if (b->orders.len == CAPACITY) return FULL;
        table_add(&b->orders, place, (struct Order){m.number, m.price, m.amount});
        return mul(m.amount, 8);
    case ORDERS_FILL: return fill(b, &(struct Part){m.number, m.amount}, 1);
    case ORDERS_CANCEL: return table_remove(&b->orders, m.number, &o) ? mul(o.amount, 8) : UNKNOWN;
    case ORDERS_BASKET: return fill(b, &parts[at_lanes(m.number, m.amount, parts_count)], m.amount);
    default: abort();
    }
}

// The answer: 8 times the amount, or the reason why the message is wrong.
static int64_t handle(struct Book *b, struct Message m, const struct Part *parts, int64_t parts_count) {
    int64_t answer = change(b, m, parts, parts_count);
    if (answer >= 8) b->accepted = add(b->accepted, 1);
    return answer;
}
#endif
