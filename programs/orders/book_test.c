#include "../common/book_steps.h"
#include "book.h"

// Does the steps of book_steps.c with two books of the measured program.
int main(void) {
    static struct Part parts[STEP_PARTS];
    struct Book books[2] = {book_new(), book_new()};
    for (int32_t what; (what = step_next()) != STEP_END;) {
        struct Book *b = &books[step_book()];
        struct Message m;
        if (what == STEP_MESSAGE) {
            step_message(&m, parts);
            step_answer(handle(b, m, parts, STEP_PARTS));
        } else if (what == STEP_STATE) {
            step_sums(b->accepted, b->cash, b->traded, b->orders.len);
            for (int64_t i = 0; i < b->orders.len; i++) {
                const struct Order *o = &b->orders.orders[i];
                step_order(o->number, o->price, o->amount);
            }
        } else {
            const struct Order *o = table_find(&b->orders, step_number());
            if (o) step_order(o->number, o->price, o->amount);
        }
    }
    table_free(&books[0].orders);
    table_free(&books[1].orders);
}
