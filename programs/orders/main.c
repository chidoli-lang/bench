#include "../common/run.h"
#include "book.h"

enum { FRAMES = 1050, PARTS = ORDERS_MESSAGES * ORDERS_PARTS_MAX };

struct Results {
    uint64_t answers;
    int64_t accepted, cash, traded, open;
};

static struct Results step(struct Book *b, const struct Message *messages, const struct Part *parts) {
    uint64_t answers = 0;
    for (int64_t i = 0; i < ORDERS_MESSAGES; i++) {
        answers = answers * 31 + (uint64_t)handle(b, messages[at(i, ORDERS_MESSAGES)], parts, PARTS);
    }
    return (struct Results){answers, b->accepted, b->cash, b->traded, b->orders.len};
}

static void put_state(const struct Book *b, const struct Orders *source) {
    if (orders_count(source) != b->orders.len) abort();
    for (int64_t i = 0; i < b->orders.len; i++) {
        const struct Order *o = table_find(&b->orders, orders_number(source, i));
        if (!o) abort();
        bench_put_i64(o->number);
        bench_put_i64(o->price);
        bench_put_i64(o->amount);
    }
}

int main(void) {
    static struct Message messages[ORDERS_MESSAGES];
    static struct Part parts[PARTS];
    static struct Results results[FRAMES];
    struct Book book = book_new();
    struct Orders *source = orders_open(CAPACITY, bench_bias());
    if (!source) abort();
    for (int64_t frame = 0; frame < FRAMES; frame++) {
        orders_frame(source, messages, parts);
        bench_start(frame);
        results[at(frame, FRAMES)] = step(&book, messages, parts);
        int32_t due = bench_stop();
        if (due == 0) continue;
        for (int64_t i = frame + 1 - due; i <= frame; i++) {
            struct Results r = results[at(i, FRAMES)];
            bench_put_i64((int64_t)r.answers);
            bench_put_i64(r.accepted);
            bench_put_i64(r.cash);
            bench_put_i64(r.traded);
            bench_put_i64(r.open);
        }
        put_state(&book, source);
    }
    bench_finish();
    orders_close(source);
    table_free(&book.orders);
}
