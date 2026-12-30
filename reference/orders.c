// Build with -DCAPACITY=64 or -DCAPACITY=4096. Beside the modes of reference.h:
//
//   replay LIST          handles the messages of a list from an empty book; after
//                        each a line with the state and a digest of all orders
//   states LIST A B      writes the complete state after each of the messages A to
//                        B, counted from 1
//   right LIST           prints the list without the wrong messages
//   messages SEED N      prints the messages of the first N frames for a seed
//
// The form of a list and of the output is in workloads/orders.md. "-" as LIST is
// the standard input.
#define EXTRA_MODES
#include "../shared/orders_messages.h"
#include "reference.h"

struct Order { int64_t number, price, amount; };
// The orders stand in one array by rising number and are searched from its start. Before each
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
static void drop(struct Order *o) {
    struct Order *end = book.orders + book.count--;
    memmove(o, o + 1, (size_t)(end - o - 1) * sizeof *o);
}
static void insert(struct Order o) {
    int64_t i = book.count++;
    for (; i > 0 && book.orders[i - 1].number > o.number; i--) book.orders[i] = book.orders[i - 1];
    book.orders[i] = o;
}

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
        insert((struct Order){m.number, m.price, m.amount});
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

// Handles one message completely.
static int64_t step(struct Message m) {
    before = book;
    int64_t answer = handle(m);
    if (answer < 8) book = before;
    else book.accepted++;
    return answer;
}

static void frame(int64_t number) {
    (void)number;
    orders_frame(source, messages, parts);
    uint64_t answers = 0;
    for (int64_t i = 0; i < ORDERS_MESSAGES; i++) {
        int64_t answer = step(messages[i]);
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

static void put_book(void) {
    put_i64(book.accepted);
    put_i64(book.cash);
    put_i64(book.traded);
    put_i64(book.count);
    put_i64(CAPACITY - book.count);
    for (int64_t i = 0; i < book.count; i++) {
        put_i64(book.orders[i].number);
        put_i64(book.orders[i].price);
        put_i64(book.orders[i].amount);
    }
}

static void print_message(struct Message m) {
    switch (m.kind) {
    case ORDERS_ADD: printf("ADD %" PRId64 " %" PRId64 " %" PRId64 "\n", m.number, m.price, m.amount); break;
    case ORDERS_FILL: printf("FILL %" PRId64 " %" PRId64 "\n", m.number, m.amount); break;
    case ORDERS_CANCEL: printf("CANCEL %" PRId64 "\n", m.number); break;
    default:
        printf("BASKET %" PRId64, m.amount);
        for (int64_t i = 0; i < m.amount; i++) {
            printf(" %" PRId64 " %" PRId64, parts[m.number + i].number, parts[m.number + i].amount);
        }
        putchar('\n');
    }
}

static int64_t line_number;
static int64_t value(char **s, int64_t max) {
    char *end;
    errno = 0;
    long long n = **s == ' ' ? strtoll(*s + 1, &end, 10) : 0;
    if (errno || n < 1 || n > max || end[-1] < '0' || end[-1] > '9') {
        fprintf(stderr, "line %" PRId64 ": a number from 1 to %" PRId64 " is needed\n", line_number, max);
        exit(2);
    }
    *s = end;
    return n;
}

// The next message; its parts go to the start of `parts`. 0 at the end.
static int read_message(FILE *f, struct Message *m) {
    char line[512], *s;
    do {
        if (!fgets(line, sizeof line, f)) {
            if (ferror(f)) exit(1);
            return 0;
        }
        line_number++;
        s = strchr(line, '\n');
        if (!s) {
            fprintf(stderr, "line %" PRId64 ": too long, or without an end\n", line_number);
            exit(2);
        }
        *s = 0;
    } while (line[0] == '#');
    *m = (struct Message){0};
    s = line + strcspn(line, " ");
    size_t word = (size_t)(s - line);
    int known = 1;
    if (word == 3 && memcmp(line, "ADD", 3) == 0) {
        m->kind = ORDERS_ADD;
        m->number = value(&s, INT64_MAX);
        m->price = value(&s, INT64_MAX);
        m->amount = value(&s, 100000000000000000);
    } else if (word == 4 && memcmp(line, "FILL", 4) == 0) {
        m->kind = ORDERS_FILL;
        m->number = value(&s, INT64_MAX);
        m->amount = value(&s, INT64_MAX);
    } else if (word == 6 && memcmp(line, "CANCEL", 6) == 0) {
        m->kind = ORDERS_CANCEL;
        m->number = value(&s, INT64_MAX);
    } else if (word == 6 && memcmp(line, "BASKET", 6) == 0) {
        m->kind = ORDERS_BASKET;
        m->amount = value(&s, ORDERS_PARTS_MAX);
        for (int64_t i = 0; i < m->amount; i++) {
            parts[i].number = value(&s, INT64_MAX);
            parts[i].amount = value(&s, INT64_MAX);
        }
    } else {
        known = 0;
    }
    if (!known || *s || (m->kind == ORDERS_BASKET && m->amount < 2)) {
        fprintf(stderr, "line %" PRId64 ": not a message\n", line_number);
        exit(2);
    }
    return 1;
}

static int extra(int argc, char **argv) {
    const char *what = argc > 1 ? argv[1] : "";
    if (argc == 4 && strcmp(what, "messages") == 0) {
        source = orders_open(CAPACITY, number_of(argv[2], 1000000000));
        if (!source) return 1;
        for (int64_t n = number_of(argv[3], 1000000); n > 0; n--) {
            orders_frame(source, messages, parts);
            for (int64_t i = 0; i < ORDERS_MESSAGES; i++) print_message(messages[i]);
        }
        return 0;
    }
    int replay = argc == 3 && strcmp(what, "replay") == 0;
    int right = argc == 3 && strcmp(what, "right") == 0;
    int states = argc == 5 && strcmp(what, "states") == 0;
    if (!replay && !right && !states) return -1;
    int64_t from = states ? number_of(argv[3], INT64_MAX) : 0, to = states ? number_of(argv[4], INT64_MAX) : 0;
    FILE *f = strcmp(argv[2], "-") == 0 ? stdin : fopen(argv[2], "r");
    if (!f) {
        perror(argv[2]);
        return 1;
    }
    struct Message m;
    for (int64_t i = 1; read_message(f, &m); i++) {
        int64_t answer = step(m);
        if (replay) {
            digest = UINT64_C(14695981039346656037);
            put_book();
            printf("%" PRId64 " %" PRId64 " %" PRId64 " %" PRId64 " %" PRId64 " %" PRId64 " %" PRId64 " %" PRIu64 "\n", i, answer,
                   book.accepted, book.cash, book.traded, book.count, CAPACITY - book.count, digest);
        } else if (right) {
            if (answer >= 8) print_message(m);
        } else if (i >= from && i <= to) {
            mode = WRITE;
            put_i64(answer);
            put_book();
        }
    }
    return 0;
}
