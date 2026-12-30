// Plays the list of messages in the file BOOK_LIST with two books of a program and with the
// reference program. Book 0 gets all messages, book 1 only the right ones.
//   - Every answer must be that of the reference program, in both books.
//   - After every message the sums and all orders of book 0 must be those of the reference
//     program. With 64 orders, and with 4,096 after each wrong message and at the end, they
//     are compared field by field; after the right messages of the large book by the number
//     of orders and a sum over all fields of all orders.
//   - After a wrong message book 0 must list the same orders with the same fields in the
//     same order as before it. Before and after it every number in the book must find its
//     order, and the numbers of the message and every number that ever left the book nothing.
//     Book 1, which does not get the message, is asked the same.
//     After a right message this is asked for its numbers and the last 8 that left.
//   - Book 1 is what book 0 would be without the wrong messages. After each of them it must
//     hold and find the same as book 0, and it gives the same answers to all messages after it.
//   - At the end of the list every number that ever left is looked for in both. Then both
//     get the same further messages, wrong ones too, see further(), and all is compared again.
// With BOOK_TEST=each both books get the same further messages after each wrong message, see
// after_wrong(). They leave the orders as they were, so the list goes on after them. Before
// them only book 0 got the wrong message. So what one wrong message broke cannot be put right
// by a later one before it is seen. Here the last 256 numbers that left are looked for.
// With BOOK_TEST=frames the messages are those of the 1,050 frames of the workload, with
// their parts where they are when the workload is measured. Every answer is compared, and
// after each frame everything as after a wrong message of BOOK_TEST=each.
// With BOOK_TEST=over there are two messages beyond the limits of the page. 8 times the
// amount of the first is just below 2^63, and it must be answered. The amount of the second
// is larger by 1. The class "same checks" must stop. The error output says when the second
// was given, and when it was answered.
#pragma GCC diagnostic ignored "-Wunused-function"
#define ORDERS_LISTS
#include "../../reference/orders.c"
#include "book_steps.h"

int64_t bench_bias(void) { return 0; }
static void reference_value(uint64_t v) { (void)v; }
static void put_item(int64_t v) { (void)v; }

enum { LEFT = 256, PLACES = 4 * CAPACITY };

struct Step {
    int64_t number; // of STEP_FIND
    int64_t at;     // not -1: the step is done for ever[at] and all after it
    int8_t what, book, exact, unchanged;
};
static struct Step *queue;
static int64_t queued, queue_room, next, played, wrong, finds;
static FILE *list;
static int over, each, frames;
static int64_t more;   // messages that are not in the list
static int64_t series; // how often after_wrong() was done

static struct Message message;
static int64_t want_answer;
static struct Order lists[2][CAPACITY], *now = lists[0], *last = lists[1]; // of book 0
static int64_t last_count, orders, answers, sums;
static int64_t *left, left_count, left_room; // numbers that left the book, one each time
static int64_t *ever, ever_count, ever_room; // the same, each once
static int64_t *seen, seen_places;           // a table to find them, 0 where it is free
static uint64_t got_sum, want_sum;

static void fail(const char *what) {
    static const char *const names[] = {"the end", "message", "state", "find"};
    struct Step s = queue[next > 0 ? next - 1 : 0];
    printf("after %" PRId64 " messages (line %" PRId64 ") and %" PRId64 " more, book %d, %s %" PRId64 ": %s\n", played, line_number, more, s.book, names[s.what], s.number, what);
    fflush(stdout);
    _Exit(1);
}

static uint64_t mixed(struct Order o) {
    uint64_t z = (uint64_t)o.number * UINT64_C(0x9E3779B97F4A7C15);
    z = ((z ^ z >> 32) + (uint64_t)o.price) * UINT64_C(0xBF58476D1CE4E5B9);
    z = ((z ^ z >> 32) + (uint64_t)o.amount) * UINT64_C(0x94D049BB133111EB);
    return z ^ z >> 29;
}

// The orders of the reference program by number, made again when they are needed.
static const struct Order *index_[PLACES];
static int8_t listed[PLACES]; // for an exact comparison: whether the order was in the list
static int index_made; // for the orders as they are now
static void make_index(void) {
    if (index_made) return;
    index_made = 1;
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

static void *larger(void *of, int64_t *room, size_t size) {
    *room = 2 * *room + 1000;
    of = realloc(of, (size_t)*room * size);
    if (!of) exit(2);
    return of;
}

static void push(int what, int which, int64_t number, int exact, int unchanged) {
    if (queued == queue_room) queue = larger(queue, &queue_room, sizeof *queue);
    queue[queued++] = (struct Step){number, -1, (int8_t)what, (int8_t)which, (int8_t)exact, (int8_t)unchanged};
}
static void find_left(int which, int64_t most) {
    for (int64_t i = left_count > most ? left_count - most : 0; i < left_count; i++) push(STEP_FIND, which, left[i], 0, 0);
}
static void find_ever(int which) {
    if (ever_count == 0) return;
    push(STEP_FIND, which, ever[0], 0, 0);
    queue[queued - 1].at = 0;
}
static void find_numbers(int which, const int64_t *numbers, int64_t n) {
    for (int64_t i = 0; i < n; i++) push(STEP_FIND, which, numbers[i], 0, 0);
}
// Every number in the book, and those that left it: all, or the last ones.
static void find_all(int which, int all) {
    make_index();
    for (int64_t i = 0; i < book->count; i++) push(STEP_FIND, which, book->orders[i].number, 0, 0);
    if (all) find_ever(which);
    else find_left(which, LEFT);
}
static void both_books(int all) {
    for (int which = 0; which < 2; which++) {
        push(STEP_STATE, which, 0, 1, 0);
        find_all(which, all);
    }
}

static int64_t *seen_place(int64_t number) {
    uint64_t p = (uint64_t)number * UINT64_C(0x9E3779B97F4A7C15) >> 32;
    while (seen[p % (uint64_t)seen_places] != 0 && seen[p % (uint64_t)seen_places] != number) p++;
    return &seen[p % (uint64_t)seen_places];
}
static void note_left(int64_t number) {
    if (left_count == left_room) left = larger(left, &left_room, sizeof *left);
    left[left_count++] = number;
    if (2 * ever_count >= seen_places) {
        free(seen);
        seen_places = 2 * seen_places + 1000;
        seen = calloc((size_t)seen_places, sizeof *seen);
        if (!seen) exit(2);
        for (int64_t i = 0; i < ever_count; i++) *seen_place(ever[i]) = ever[i];
    }
    int64_t *place = seen_place(number);
    if (*place) return;
    *place = number;
    if (ever_count == ever_room) ever = larger(ever, &ever_room, sizeof *ever);
    ever[ever_count++] = number;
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

// The next number from *number on that no open order has.
static int64_t fresh(int64_t *number) {
    while (ordered(*number)) ++*number;
    return (*number)++;
}

// The answer that the next of the messages below must have, or 0 for any. It is compared with
// the reference program, so that they do what is said here.
static int64_t must;

// The messages after the list. Some orders are cancelled, so that 40 are free. Then for each
// n from 2 to 8, n orders are added, with numbers that were used before if there are such, and
// one basket uses all of them up; for n up to 7 it takes two parts from the first. If `cash`
// is full it is refused and they stay; there is room for all 35. The book is filled, and
// refuses one order more and one that is there. 0 at the end.
static int further(struct Message *m) {
    enum { FREE = 40 };
    static int64_t phase, added, number = 1, new_numbers[ORDERS_PARTS_MAX];
    must = 0;
    if (phase == 0) {
        if (book->count > CAPACITY - FREE) {
            *m = (struct Message){ORDERS_CANCEL, book->orders[more * 7 % book->count].number, 0, 0};
            return 1;
        }
        phase = 2;
    }
    if (phase <= ORDERS_PARTS_MAX) {
        if (added == 0) number = 1;
        if (added < phase) {
            new_numbers[added] = fresh(&number);
            *m = (struct Message){ORDERS_ADD, new_numbers[added++], 1, 3};
            must = 24;
            return 1;
        }
        int64_t n = 0;
        for (int64_t i = 0; i < phase; i++) parts[n++] = (struct Part){new_numbers[i], i == 0 && phase < ORDERS_PARTS_MAX ? 1 : 3};
        if (phase < ORDERS_PARTS_MAX) parts[n++] = (struct Part){new_numbers[0], 2};
        *m = (struct Message){ORDERS_BASKET, 0, 0, n};
        if (book->cash < INT64_MAX - 24) must = 24 * phase;
        phase++;
        added = 0;
        return 1;
    }
    if (phase == ORDERS_PARTS_MAX + 1) {
        *m = (struct Message){ORDERS_ADD, fresh(&number), 1, 1};
        must = 8;
        if (book->count == CAPACITY) phase++, must = FULL;
        return 1;
    }
    *m = (struct Message){ORDERS_ADD, book->orders[CAPACITY / 2].number, 1, 1};
    must = EXISTS;
    return phase++ == ORDERS_PARTS_MAX + 2;
}

// The messages after a wrong one: up to 16 orders are cancelled and added again, new ones
// fill the book, it refuses one order more and one that is there, and the new ones are
// cancelled. This changes no order in the end, and neither `cash` nor `traded`, so what the
// list tests afterwards stays the same. *all: compare everything after this message.
// 0 at the end.
static int after_wrong(struct Message *m, int *all) {
    static struct Order again[16];
    static int64_t new_numbers[CAPACITY], count, at, added, number;
    static int phase;
    *all = 0;
    if (phase == 0) {
        count = book->count < 16 ? book->count : 16;
        for (int64_t i = 0; i < count; i++) again[i] = book->orders[i * book->count / count];
        at = added = 0;
        number = 1;
        phase = 1;
    }
    if (phase == 1) {
        if (at < count) {
            *m = (struct Message){ORDERS_CANCEL, again[at].number, 0, 0};
            must = again[at++].amount * 8;
            return 1;
        }
        at = 0;
        phase = 2;
    }
    if (phase == 2) {
        if (at < count) {
            *m = (struct Message){ORDERS_ADD, again[at].number, again[at].price, again[at].amount};
            must = again[at++].amount * 8;
            return 1;
        }
        phase = 3;
    }
    if (phase == 3) {
        int64_t n = fresh(&number);
        *m = (struct Message){ORDERS_ADD, n, 1, 1};
        must = 8;
        if (book->count == CAPACITY) phase = 4, must = FULL;
        else new_numbers[added++] = n;
        return 1;
    }
    if (phase == 4) {
        *m = (struct Message){ORDERS_ADD, book->orders[CAPACITY / 2].number, 1, 1};
        must = EXISTS;
        *all = 1;
        phase = 5;
        return 1;
    }
    if (added > 0) {
        *m = (struct Message){ORDERS_CANCEL, new_numbers[--added], 0, 0};
        must = 8;
        *all = added == 0;
        return 1;
    }
    phase = 0;
    return 0;
}

// The next message of the frames; its parts go to the start of `parts`. 0 at the end.
static struct Message sent; // the same message with its own place of the parts
static struct Part of_frame[STEP_PARTS];
static int from_frame;
static int frame_message(struct Message *m) {
    if (played == (int64_t)FRAMES * ORDERS_MESSAGES) return 0;
    int64_t i = played % ORDERS_MESSAGES;
    if (i == 0) {
        if (played == 0) setup();
        orders_frame(source, messages, of_frame);
    }
    sent = *m = messages[i];
    if (m->kind == ORDERS_BASKET) {
        memcpy(parts, &of_frame[m->number], (size_t)m->amount * sizeof *parts);
        m->number = 0;
    }
    return 1;
}

static void plan(void) {
    static enum { IN_LIST, AFTER_WRONG, AFTER_LIST, ENDED } where;
    queued = next = 0;
    if (over) {
        if (played == 2) {
            printf("went on after an overflow\n");
            fflush(stdout);
            _Exit(0); // status 0, since test_one.sh wants a stop
        }
        message = (struct Message){ORDERS_ADD, 1 + played, 1, (INT64_C(1) << 60) - 1 + played};
        if (played++ == 0) want_answer = step(message);
        push(STEP_MESSAGE, 0, message.number, 0, 0);
        return;
    }
    if (where == ENDED) return;
    int all = 0;
    if (where == AFTER_WRONG && !after_wrong(&message, &all)) where = IN_LIST, series++;
    from_frame = 0;
    if (where == IN_LIST) {
        if (frames ? !frame_message(&message) : !read_message(list, &message)) {
            where = AFTER_LIST;
            both_books(1);
            return;
        }
        from_frame = frames;
        must = 0;
        played++;
    } else if (where == AFTER_LIST && !further(&message)) {
        where = ENDED;
        both_books(1);
        return;
    }
    int in_list = where == IN_LIST;
    if (!in_list) more++;
    int64_t numbers[ORDERS_PARTS_MAX], n = message.kind == ORDERS_BASKET ? message.amount : 1;
    for (int64_t i = 0; i < n; i++) numbers[i] = message.kind == ORDERS_BASKET ? parts[i].number : message.number;
    int there[ORDERS_PARTS_MAX];
    for (int64_t i = 0; i < n; i++) there[i] = ordered(numbers[i]) != NULL;
    want_sum -= named();
    want_answer = step(message);
    want_sum += named();
    index_made = 0;
    if (must && want_answer != must) {
        printf("the test itself is wrong: the answer is %" PRId64 " and not %" PRId64 "\n", want_answer, must);
        fail("not the message that was meant");
    }
    int is_wrong = want_answer < 8, both = !in_list || !is_wrong;
    for (int64_t i = 0; i < n; i++) {
        for (int64_t k = 0; k < i; k++) there[i] = there[i] && numbers[k] != numbers[i];
        if (there[i] && !ordered(numbers[i])) note_left(numbers[i]);
    }
    if (in_list && is_wrong) wrong++;
    if (from_frame || where == AFTER_WRONG) {
        push(STEP_MESSAGE, 0, message.number, 0, 0);
        if (both) push(STEP_MESSAGE, 1, message.number, 0, 0);
        if (all || (from_frame && played % ORDERS_MESSAGES == 0)) both_books(0);
        return;
    }
    // A wrong message changes nothing in the reference program, so before it the same is right.
    if (is_wrong) {
        for (int which = 0; which < 2; which++) {
            find_all(which, !each);
            find_numbers(which, numbers, n);
        }
    }
    push(STEP_MESSAGE, 0, message.number, 0, 0);
    push(STEP_STATE, 0, 0, is_wrong || CAPACITY == 64, is_wrong);
    if (both) push(STEP_MESSAGE, 1, message.number, 0, 0);
    if (is_wrong) push(STEP_STATE, 1, 0, 1, 0);
    for (int which = 0; which < 2; which++) {
        if (!is_wrong) find_left(which, 8);
        else if (which == 0 || both) find_all(which, !each);
        find_numbers(which, numbers, n);
    }
    if (in_list && is_wrong && each) where = AFTER_WRONG;
}

static void check(struct Step s) {
    if (s.what == STEP_MESSAGE) {
        if (answers != 1 || orders || sums) fail("not one answer");
    } else if (s.what == STEP_FIND) {
        finds++;
        const struct Order *o = index_made ? *indexed(s.number) : ordered(s.number);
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

static void clear(void) {
    orders = answers = sums = 0;
    got_sum = 0;
}
// The program asks for a step before anything else, and for none after the last.
static struct Step *current(void) {
    if (next == 0) {
        fprintf(stderr, "no step was asked for\n");
        _Exit(2);
    }
    return &queue[next - 1];
}

int32_t step_next(void) {
    static int begun, ended;
    if (ended) return STEP_END;
    if (!begun++) {
        const char *test = getenv("BOOK_TEST"), *name = getenv("BOOK_LIST");
        if (!test) test = "";
        over = strcmp(test, "over") == 0;
        each = strcmp(test, "each") == 0;
        frames = strcmp(test, "frames") == 0;
        if (*test && !over && !each && !frames) exit(2);
        if (!over && !frames && (!name || !(list = fopen(name, "r")))) {
            fprintf(stderr, "BOOK_LIST names no list\n");
            exit(2);
        }
        if (!over) {
            // The empty book, before the first message.
            push(STEP_STATE, 0, 0, 1, 1);
            push(STEP_STATE, 1, 0, 1, 0);
        }
    } else {
        struct Step *s = current();
        check(*s);
        if (s->at >= 0 && ++s->at < ever_count) {
            s->number = ever[s->at];
            clear();
            return s->what;
        }
    }
    if (next == queued) plan();
    clear();
    if (next == queued) {
        printf("same: %" PRId64 " messages, %" PRId64 " wrong, %" PRId64 " series after a wrong one, %" PRId64 " more, %" PRId64 " numbers looked up\n", played, wrong, series, more, finds);
        if (fflush(stdout) || ferror(stdout)) exit(1);
        ended = 1;
        return STEP_END;
    }
    return queue[next++].what;
}
int32_t step_book(void) { return next > 0 ? queue[next - 1].book : 0; }
int64_t step_number(void) { return current()->number; }

void step_message(struct Message *m, struct Part *out) {
    if (current()->what != STEP_MESSAGE) fail("no message was meant");
    if (over && played == 2) fprintf(stderr, "given\n");
    if (from_frame) {
        // All parts of the frame at once, as the workload gives them.
        if (current()->book == 0 && played % ORDERS_MESSAGES == 1) memcpy(out, of_frame, sizeof of_frame);
        *m = sent;
        return;
    }
    *m = message;
    if (message.kind != ORDERS_BASKET) return;
    // At another place each time, the last one included.
    m->number = STEP_PARTS - message.amount - (played + more) * 8 % (STEP_PARTS - 8);
    memcpy(&out[m->number], parts, (size_t)message.amount * sizeof *parts);
}
void step_answer(int64_t answer) {
    if (current()->what != STEP_MESSAGE) fail("no answer was meant");
    answers++;
    if (over && played == 2) {
        fprintf(stderr, "answered\n");
        return;
    }
    if (answer != want_answer) {
        printf("%" PRId64 " and must be %" PRId64 "\n", answer, want_answer);
        fail("another answer");
    }
}
void step_sums(int64_t accepted, int64_t cash, int64_t traded, int64_t open) {
    if (current()->what != STEP_STATE) fail("no sums were meant");
    sums++;
    if (accepted != book->accepted || cash != book->cash || traded != book->traded || open != book->count) fail("other sums");
}
void step_order(int64_t number, int64_t price, int64_t amount) {
    if (current()->what == STEP_MESSAGE) fail("no order was meant");
    if (orders == CAPACITY) fail("too many orders");
    struct Order o = {number, price, amount};
    now[orders++] = o;
    got_sum += mixed(o);
}
