// Plays the list of messages in the file BOOK_LIST with two books of a program and with the
// reference program. Book 0 gets all messages, book 1 only the right ones.
//   - Every answer must be that of the reference program, in both books.
//   - After every message the sums and all orders of book 0 must be those of the reference
//     program. With 64 orders, and with 4,096 after each wrong message and at the end, they
//     are compared field by field; after the right messages of the large book by the number
//     of orders and a sum over all fields of all orders.
//   - After a wrong message book 0 must list the same orders with the same fields in the
//     same order as before it. Every number in the book must find its order, and the numbers
//     of the message and the last 64 that left the book find what the reference program does.
//   - Book 1 is what book 0 would be without the wrong messages. After each of them it must
//     hold the same as book 0, and it gives the same answers to all messages after it.
// With BOOK_TEST=over the only message has an amount beyond the limits of the page, so that
// 8 times the amount does not fit. The class "same checks" must stop.
#pragma GCC diagnostic ignored "-Wunused-function"
#define ORDERS_LISTS
#include "../../reference/orders.c"
#include "book_steps.h"

int64_t bench_bias(void) { return 0; }
static void reference_value(uint64_t v) { (void)v; }
static void put_item(int64_t v) { (void)v; }

enum { LEFT = 64, PLACES = 4 * CAPACITY, QUEUE = CAPACITY + LEFT + ORDERS_PARTS_MAX + 8 };

struct Step {
    int64_t number; // of STEP_FIND
    int8_t what, book, exact, unchanged;
};
static struct Step queue[QUEUE];
static int64_t queued, next, played, wrong, finds;
static FILE *list;
static int over, ended;

static struct Message message;
static int64_t want_answer;
static struct Order lists[2][CAPACITY], *now = lists[0], *last = lists[1]; // of book 0
static int64_t last_count, orders, answers, sums;
static int64_t left[LEFT], left_count; // numbers that left the book
static uint64_t got_sum, want_sum;

static void fail(const char *what) {
    static const char *const names[] = {"the end", "message", "state", "find"};
    struct Step s = queue[next > 0 ? next - 1 : 0];
    printf("after %" PRId64 " messages (line %" PRId64 "), book %d, %s %" PRId64 ": %s\n", played, line_number, s.book, names[s.what], s.number, what);
    fflush(stdout);
    _Exit(1);
}

static uint64_t mixed(struct Order o) {
    uint64_t z = 0;
    for (int i = 0; i < 3; i++) {
        z = (z ^ (uint64_t)(i == 0 ? o.number : i == 1 ? o.price : o.amount)) * UINT64_C(0x9E3779B97F4A7C15);
        z = (z ^ (z >> 32)) * UINT64_C(0xBF58476D1CE4E5B9);
        z ^= z >> 29;
    }
    return z;
}

// The orders of the reference program by number, made again when they are needed.
static const struct Order *index_[PLACES];
static int8_t listed[PLACES]; // for an exact comparison: whether the order was in the list
static void make_index(void) {
    memset(index_, 0, sizeof index_);
    for (int64_t i = 0; i < book->count; i++) {
        uint64_t p = (uint64_t)book->orders[i].number * UINT64_C(0x9E3779B97F4A7C15) >> 40;
        while (index_[p % PLACES]) p++;
        index_[p % PLACES] = &book->orders[i];
    }
}
static const struct Order **indexed(int64_t number) {
    uint64_t p = (uint64_t)number * UINT64_C(0x9E3779B97F4A7C15) >> 40;
    while (index_[p % PLACES] && index_[p % PLACES]->number != number) p++;
    return &index_[p % PLACES];
}

static void push(int what, int which, int64_t number, int exact, int unchanged) {
    if (queued == QUEUE) exit(2);
    queue[queued++] = (struct Step){number, (int8_t)what, (int8_t)which, (int8_t)exact, (int8_t)unchanged};
}
static void find_all(void) {
    for (int64_t i = 0; i < book->count; i++) push(STEP_FIND, 0, book->orders[i].number, 0, 0);
    for (int64_t i = 0; i < left_count && i < LEFT; i++) push(STEP_FIND, 0, left[i], 0, 0);
}

// The order in the reference program, which keeps them by rising number, or NULL.
static const struct Order *ordered(int64_t number) {
    int64_t low = 0, high = book->count;
    while (low < high) {
        int64_t middle = (low + high) / 2;
        if (book->orders[middle].number < number) low = middle + 1;
        else high = middle;
    }
    return low < book->count && book->orders[low].number == number ? &book->orders[low] : NULL;
}

// The part of the reference sum that belongs to the orders of the message, each once.
static uint64_t named(void) {
    int64_t n = message.kind == ORDERS_BASKET ? message.amount : 1;
    uint64_t sum = 0;
    for (int64_t i = 0; i < n; i++) {
        int64_t number = message.kind == ORDERS_BASKET ? parts[i].number : message.number;
        int again = 0;
        for (int64_t k = 0; k < i; k++) again |= parts[k].number == number;
        const struct Order *o = again ? NULL : ordered(number);
        if (o) sum += mixed(*o);
    }
    return sum;
}

static void plan(void) {
    queued = next = 0;
    if (over) {
        if (played++) {
            printf("went on after an overflow\n");
            fflush(stdout);
            _Exit(0); // status 0, since test_one.sh wants a stop
        }
        message = (struct Message){ORDERS_ADD, 1, 1, INT64_C(1) << 62};
        push(STEP_MESSAGE, 0, 1, 0, 0);
        return;
    }
    if (!read_message(list, &message)) {
        if (!ended++) {
            push(STEP_STATE, 0, 0, 1, 1);
            push(STEP_STATE, 1, 0, 1, 0);
            find_all();
        }
        return;
    }
    played++;
    int64_t numbers[ORDERS_PARTS_MAX], n = message.kind == ORDERS_BASKET ? message.amount : 1;
    for (int64_t i = 0; i < n; i++) numbers[i] = message.kind == ORDERS_BASKET ? parts[i].number : message.number;
    int there[ORDERS_PARTS_MAX];
    for (int64_t i = 0; i < n; i++) there[i] = ordered(numbers[i]) != NULL;
    want_sum -= named();
    want_answer = step(message);
    want_sum += named();
    int is_wrong = want_answer < 8;
    push(STEP_MESSAGE, 0, message.number, 0, 0);
    push(STEP_STATE, 0, 0, is_wrong || CAPACITY == 64, is_wrong);
    if (is_wrong) {
        wrong++;
        push(STEP_STATE, 1, 0, 1, 0);
        find_all();
        for (int64_t i = 0; i < n; i++) push(STEP_FIND, 0, numbers[i], 0, 0);
    } else {
        push(STEP_MESSAGE, 1, message.number, 0, 0);
        for (int64_t i = 0; i < n; i++) {
            if (there[i] && !ordered(numbers[i])) left[left_count++ % LEFT] = numbers[i];
        }
    }
}

static void check(struct Step s) {
    if (s.what == STEP_MESSAGE) {
        if (answers != 1 || orders || sums) fail("not one answer");
    } else if (s.what == STEP_FIND) {
        finds++;
        const struct Order *o = *indexed(s.number);
        if (answers || sums || orders != (o != NULL)) fail(o ? "nothing was found" : "something was found");
        if (o && memcmp(o, now, sizeof *o)) fail("another order was found");
    } else {
        if (answers || sums != 1) fail("not the sums once");
        if (orders != book->count) fail("another number of orders is listed");
        if (got_sum != want_sum) fail("other orders");
        if (s.exact) {
            make_index();
            memset(listed, 0, sizeof listed);
            for (int64_t i = 0; i < orders; i++) {
                const struct Order **o = indexed(now[i].number);
                if (!*o || memcmp(*o, &now[i], sizeof **o)) fail("an order differs");
                if (listed[o - index_]++) fail("an order is listed twice");
            }
        }
        if (s.unchanged && (orders != last_count || memcmp(now, last, (size_t)orders * sizeof *now))) fail("the orders are listed in another way than before");
        if (s.book == 0) {
            struct Order *kept = last;
            last = now;
            now = kept;
            last_count = orders;
        }
    }
}

int32_t step_next(void) {
    if (!list && !over) {
        const char *test = getenv("BOOK_TEST"), *name = getenv("BOOK_LIST");
        over = test && strcmp(test, "over") == 0;
        if (!over && (!name || !(list = fopen(name, "r")))) {
            fprintf(stderr, "BOOK_LIST names no list\n");
            exit(2);
        }
        if (!over) {
            // The empty book, before the first message.
            push(STEP_STATE, 0, 0, 1, 1);
            push(STEP_STATE, 1, 0, 1, 0);
        }
    } else {
        check(queue[next - 1]);
    }
    if (next == queued) plan();
    orders = answers = sums = 0;
    got_sum = 0;
    if (next == queued) {
        printf("same: %" PRId64 " messages, %" PRId64 " wrong, %" PRId64 " numbers looked up\n", played, wrong, finds);
        if (fflush(stdout) || ferror(stdout)) exit(1);
        return STEP_END;
    }
    return queue[next++].what;
}
int32_t step_book(void) { return next > 0 ? queue[next - 1].book : 0; }
int64_t step_number(void) { return queue[next - 1].number; }

void step_message(struct Message *m, struct Part *out) {
    *m = message;
    if (message.kind != ORDERS_BASKET) return;
    // At another place each time, the last one included.
    m->number = STEP_PARTS - message.amount - played * 8 % (STEP_PARTS - 8);
    memcpy(&out[m->number], parts, (size_t)message.amount * sizeof *parts);
}
void step_answer(int64_t answer) {
    answers++;
    if (over) return;
    if (answer != want_answer) {
        printf("%" PRId64 " and must be %" PRId64 "\n", answer, want_answer);
        fail("another answer");
    }
}
void step_sums(int64_t accepted, int64_t cash, int64_t traded, int64_t open) {
    sums++;
    if (accepted != book->accepted || cash != book->cash || traded != book->traded || open != book->count) fail("other sums");
}
void step_order(int64_t number, int64_t price, int64_t amount) {
    if (orders == CAPACITY) fail("too many orders");
    struct Order o = {number, price, amount};
    now[orders++] = o;
    got_sum += mixed(o);
}
