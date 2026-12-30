// Build with -DCAPACITY=64 or -DCAPACITY=4096.
#include "../shared/orders_messages.h"
#include "reference.h"

struct Order { int64_t number, price, amount; };
// The orders stand in one array and are searched from its start. Before each
// message the whole book is copied, and a wrong message gets the copy back.
struct Book { struct Order orders[CAPACITY]; int64_t count, cash, traded, accepted; };
static struct Book book, before;
static struct Orders *source;
static struct Message messages[ORDERS_MESSAGES];
static struct Part parts[ORDERS_MESSAGES * ORDERS_PARTS_MAX];

enum { EXISTS = 1, FULL = 2, UNKNOWN = 3, TOO_LARGE = 4, TOO_MUCH = 5 };

static void setup(void) {
    source = orders_open(CAPACITY, bench_bias());
    if (!source) exit(1);
}

static struct Order *find(int64_t number) {
    for (int64_t i = 0; i < book.count; i++) {
        if (book.orders[i].number == number) return &book.orders[i];
    }
    return NULL;
}
static void drop(struct Order *o) { *o = book.orders[--book.count]; }

// 0, or the reason why the part is wrong.
static int64_t fill(int64_t number, int64_t amount) {
    struct Order *o = find(number);
    int64_t cost;
    if (!o) return UNKNOWN;
    if (__builtin_mul_overflow(o->price, amount, &cost) || __builtin_add_overflow(book.cash, cost, &book.cash)) return TOO_LARGE;
    if (amount > o->amount) return TOO_MUCH;
    book.traded += amount;
    o->amount -= amount;
    if (o->amount == 0) drop(o);
    return 0;
}

// The answer: 8 times the amount, or the reason why the message is wrong.
static int64_t handle(struct Message m) {
    int64_t why = 0, total = 0;
    struct Order *o;
    switch (m.kind) {
    case ORDERS_ADD:
        if (find(m.number)) return EXISTS;
        if (book.count == CAPACITY) return FULL;
        book.orders[book.count++] = (struct Order){m.number, m.price, m.amount};
        return m.amount * 8;
    case ORDERS_FILL:
        why = fill(m.number, m.amount);
        return why ? why : m.amount * 8;
    case ORDERS_CANCEL:
        o = find(m.number);
        if (!o) return UNKNOWN;
        total = o->amount;
        drop(o);
        return total * 8;
    default:
        for (int64_t i = 0; i < m.amount; i++) {
            struct Part p = parts[m.number + i];
            why = fill(p.number, p.amount);
            if (why) return why;
            total += p.amount;
        }
        return total * 8;
    }
}

static void frame(int64_t number) {
    (void)number;
    orders_frame(source, messages, parts);
    uint64_t answers = 0;
    for (int64_t i = 0; i < ORDERS_MESSAGES; i++) {
        before = book;
        int64_t answer = handle(messages[i]);
        if (answer < 8) book = before;
        else book.accepted++;
        put_item(answer);
        answers = answers * 31 + (uint64_t)answer;
    }
    put_u64(answers);
    put_i64(book.accepted);
    put_i64(book.cash);
    put_i64(book.traded);
    put_i64(book.count);
}

static void state(void) {
    if (orders_count(source) != book.count) exit(1);
    for (int64_t i = 0; i < book.count; i++) {
        struct Order *o = find(orders_number(source, i));
        if (!o) exit(1);
        put_i64(o->number);
        put_i64(o->price);
        put_i64(o->amount);
    }
}
