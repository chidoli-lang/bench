// Makes the messages of the workload `orders`, one object file for all
// languages. It is called before the clock of a frame starts.
#ifndef ORDERS_MESSAGES_H
#define ORDERS_MESSAGES_H
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

enum { ORDERS_MESSAGES = 1000, ORDERS_PARTS_MAX = 8 };
enum { ORDERS_ADD = 0, ORDERS_FILL = 1, ORDERS_CANCEL = 2, ORDERS_BASKET = 3 };

struct Message {
    int64_t kind;   // one of the four above
    int64_t number; // the order; of a basket the index of its first part
    int64_t price;  // of an ADD, else 0
    int64_t amount; // of an ADD or FILL; of a basket the number of its parts, else 0
};
struct Part {
    int64_t number, amount;
};
struct Orders;

// capacity: orders that the book has room for, 64 or 4096. bias: 0 (see workloads/README.md),
// at most 8165336179.
struct Orders *orders_open(int64_t capacity, int64_t bias); // NULL if refused
// Writes ORDERS_MESSAGES messages and at most ORDERS_MESSAGES * ORDERS_PARTS_MAX parts.
void orders_frame(struct Orders *o, struct Message *messages, struct Part *parts);
// The orders that must be open after the messages made so far, for the last
// digest and the tests: how many, and the number of each.
int64_t orders_count(const struct Orders *o);
int64_t orders_number(const struct Orders *o, int64_t i);
void orders_close(struct Orders *o);
#ifdef __cplusplus
}
#endif
#endif
