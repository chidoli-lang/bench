// Prints a list of messages for the test of `orders` (METHOD.md, rule 3): every
// kind of wrong message at every point where it can fail, with an empty, a half
// full and a full book. After each the book is changed until it is full, so that an
// error that shows only later is found too. The arguments are the size, 64 or 4096,
// and the least and the largest number of parts of the baskets, so that the work
// can be divided; the other messages are in the list that begins with 2 parts.
//
// A line "# wrong R ..." stands before each wrong message; R is the reason that a
// program must give.
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

enum { UNKNOWN, USED_UP, PRODUCT, SUM, LATE_SUM, TOO_MUCH, REASONS };
enum { PARTLY, WHOLLY, SAME, EARLIER };
static const char *reason_name[] = {"never added", "used up by an earlier part", "product", "sum with cash", "sum with cash only after the parts before", "too much"};
static const int reason_code[] = {3, 3, 4, 4, 4, 5};
static const char *earlier_name[] = {"take a part of other orders", "use up other orders", "take from one order, the one of this part if it is there"};

struct Order { int64_t number, price, amount; };
static struct Order open[4096];
static int64_t room, count, cash, next = 1;
static int least, largest;

static void add(void) {
    struct Order o = {next, 90 + next % 21, 100 + next * 7 % 1000};
    printf("ADD %" PRId64 " %" PRId64 " %" PRId64 "\n", o.number, o.price, o.amount);
    open[count++] = o;
    next += 1 + next % 3;
}
static void cancel(int64_t i) {
    printf("CANCEL %" PRId64 "\n", open[i].number);
    open[i] = open[--count];
}
// Changes the book, fills it, tries one order more, and goes back to `n` orders.
static void refill(int64_t n) {
    // The baskets take up to 21 from the first order.
    if (count > 0 && open[0].amount > 50) {
        printf("FILL %" PRId64 " 1\n", open[0].number);
        open[0].amount--;
        cash += open[0].price;
    } else if (count > 0) {
        cancel(0);
    }
    if (count > 1) cancel(count / 2);
    if (count > 1) cancel(1);
    while (count < room) add();
    printf("# wrong 2, full book, ADD after a change\nADD %" PRId64 " 100 100\n", next);
    while (count > n) cancel(next % count);
}
static void wrong(int reason, const char *start, const char *what) { printf("# wrong %d, %s book, %s\n", reason, start, what); }

static int64_t too_large(struct Order o, int reason) {
    switch (reason) {
    case PRODUCT: return INT64_MAX / o.price + 1;
    case SUM: return INT64_MAX / o.price;
    // It fits with the cash before the message, and less than one price is left. Each
    // part before takes at least 3, so after one of them it does not fit.
    case LATE_SUM: return (INT64_MAX - cash) / o.price;
    default: return o.amount + 1;
    }
}

// n parts, the part `bad` is wrong, the ones after it would be right.
static void basket(const char *start, int n, int bad, int reason, int earlier) {
    printf("# wrong %d, %s book, BASKET of %d, part %d: %s", reason_code[reason], start, n, bad + 1, reason_name[reason]);
    if (bad > (reason == USED_UP)) printf("; the %sparts before %s", reason == USED_UP ? "other " : "", earlier_name[earlier]);
    printf("\nBASKET %d", n);
    // The bad part looks at `last`, which the parts before it have changed.
    struct Order last = count > 0 ? open[0] : (struct Order){next, 100, 100};
    for (int i = 0; i < n; i++) {
        struct Order o = count > 0 ? open[(earlier == SAME && i < bad) ? 0 : i + 1] : last;
        int64_t amount = 3;
        if (i < bad && earlier == WHOLLY) amount = o.amount;
        if (i == bad - 1 && reason == USED_UP) { // the part just before uses `last` up
            amount = last.amount;
            o = last;
        } else if (i < bad && earlier == SAME) {
            last.amount -= amount;
        }
        if (i == bad) {
            o = last;
            if (reason == UNKNOWN) o.number = next + 5;
            else if (reason != USED_UP) amount = too_large(last, reason);
        }
        printf(" %" PRId64 " %" PRId64, o.number, amount);
    }
    printf("\n");
}

static void singles(const char *start, int64_t n) {
    if (count > 0) {
        wrong(1, start, "ADD of a number that is there");
        printf("ADD %" PRId64 " 100 100\n", open[count - 1].number);
        refill(n);
    }
    if (count == room) {
        wrong(2, start, "ADD of one order too many");
        printf("ADD %" PRId64 " 100 100\n", next);
        refill(n);
    }
    wrong(3, start, "CANCEL of an order that is not there");
    printf("CANCEL %" PRId64 "\n", next + 5);
    refill(n);
    for (int r = 0; r < REASONS; r++) {
        if (r == USED_UP || r == LATE_SUM || (count == 0 && r != UNKNOWN)) continue;
        printf("# wrong %d, %s book, FILL: %s\n", reason_code[r], start, reason_name[r]);
        if (r == UNKNOWN) printf("FILL %" PRId64 " 1\n", next + 5);
        else printf("FILL %" PRId64 " %" PRId64 "\n", open[0].number, too_large(open[0], r));
        refill(n);
    }
}

static void all(const char *start, int64_t n) {
    refill(n);
    if (least == 2) singles(start, n);
    for (int size = least; size <= largest; size++) {
        for (int bad = 0; bad < size; bad++) {
            for (int r = 0; r < REASONS; r++) {
                // The part that uses the order up is one of those before, so with one
                // part before there is only one way.
                int ways = bad == 0 || (bad == 1 && r == USED_UP) ? 1 : EARLIER;
                for (int earlier = 0; earlier < ways; earlier++) {
                    // Two reasons need a part before. In an empty book only the first
                    // part can fail, and in one way.
                    if ((bad == 0 && (r == USED_UP || r == LATE_SUM)) || (count == 0 && (bad > 0 || r != UNKNOWN))) continue;
                    basket(start, size, bad, r, earlier);
                    refill(n);
                }
            }
        }
    }
}

int main(int argc, char **argv) {
    room = argc == 4 ? atoll(argv[1]) : 0;
    least = argc == 4 ? atoi(argv[2]) : 0;
    largest = argc == 4 ? atoi(argv[3]) : 0;
    if ((room != 64 && room != 4096) || least < 2 || least > largest || largest > 8) {
        fprintf(stderr, "usage: %s 64|4096 LEAST LARGEST, from 2 to 8 parts\n", argv[0]);
        return 2;
    }
    // Some cash, without which no sum can be too large. It only grows.
    printf("ADD %" PRId64 " 1000 2\nFILL %" PRId64 " 2\n", next, next);
    next++;
    cash = 2000;
    all("empty", 0);
    all("half full", room / 2);
    all("full", room);
    // The last wrong message too is followed by changes until the book is full.
    while (count > room / 2) cancel(count / 3);
    while (count < room) add();
    return fflush(stdout) || ferror(stdout) ? 1 : 0;
}
