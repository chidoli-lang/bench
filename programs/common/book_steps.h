// The test of the books of `orders` (METHOD.md, rule 3): one list of steps for all
// languages, in book_steps.c. The test program of a language has two books, asks for each
// step and does it with one of them. It has the source of the book and of the handling of
// messages from the measured program.
#ifndef BOOK_STEPS_H
#define BOOK_STEPS_H
#include "../../shared/orders_messages.h"
#ifdef __cplusplus
extern "C" {
#endif
enum { STEP_PARTS = ORDERS_MESSAGES * ORDERS_PARTS_MAX };
enum {
    STEP_END,
    STEP_MESSAGE, // get a message with step_message, handle it, step_answer
    STEP_STATE,   // step_sums, then step_order for each order in the order in which the book lists them
    STEP_FIND,    // step_order for the order with the number step_number, if it is there
};
// Checks the last step and gives the next one. It is called first, and the others only for
// the step that they belong to; book_steps.c ends the program if they are not.
int32_t step_next(void);
int32_t step_book(void); // which book, 0 or 1
// Writes the message, and its parts somewhere in `parts`, which has room for STEP_PARTS and
// is the same each time.
void step_message(struct Message *m, struct Part *parts);
int64_t step_number(void);
void step_answer(int64_t answer);
void step_sums(int64_t accepted, int64_t cash, int64_t traded, int64_t open);
void step_order(int64_t number, int64_t price, int64_t amount);
#ifdef __cplusplus
}
#endif
#endif
