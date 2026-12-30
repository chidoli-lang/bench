# `orders`: messages change an order book, and some are wrong

The workload runs with room for 64 orders (`orders_64`) and for 4,096
(`orders_4096`), as two programs from one source.

**State.** A book with

- the open orders, each with `number`, `price` and `amount` (`i64`), found by
  their number;
- `cash`, `traded` and `accepted` (`i64`), all 0 at the start.

The book is empty at the start. **Room:** 64 or 4,096 orders, and never more
open ones than that. Everything that a program needs besides, such as a table to
find orders or a copy of the book, may be asked for before the first frame too.
Its size may depend on the room only, never on how large the numbers of the
orders are: they grow without a limit, so a table with one place per number is
not allowed.

**Messages.** The functions in
[`shared/orders_messages.h`](../shared/orders_messages.h) make them, the same
for all languages: `orders_open(room, bias)` once, then `orders_frame` before
the clock of each frame. It writes 1,000 messages and the parts of the baskets.

**A message** is handled completely before the next. It is right, and then all
of its changes are made, or wrong, and then **none**. The checks of a message
are made in the order below; the first one that fails is the reason.

| Message | Checks, with the reason | Changes | Amount for the answer |
| --- | --- | --- | --- |
| `ADD` | an open order has the number: 1; the book is full: 2 | the order is open | its amount |
| `FILL` | no open order has the number: 3; `price * amount`, or `cash` with it, does not fit in an `i64`: 4; the amount is more than that of the order: 5 | see below | the amount |
| `CANCEL` | no open order has the number: 3 | the order is gone | what was left of it |
| `BASKET` | its 2 to 8 parts, one after another, each checked like a `FILL` in the book as the parts before have left it | those of all parts | the sum of the parts |

A `FILL` adds `price * amount` to `cash`, with the price of the order, adds the
amount to `traded` and takes it from the order. An order with nothing left is
gone. Several parts of a basket can fill the same order; one that an earlier
part has used up is not open any more.

**What a wrong message must leave as it was** is what METHOD.md lists under rule
3, where the test for it is described. The order in which a program lists its
orders and the handles that it gives are its own, so they are compared with
those of the same program before the message, and not with the reference
program.

**The answer** to a message is an `i64`: 8 times the amount if the message is
right, otherwise the reason, 1 to 5. A right message adds 1 to `accepted`.

These rules hold in both classes: an amount that does not fit is a wrong
message, not an error of the program.

**How** a program keeps a wrong message from changing the book is free (rule 3).
So is how it finds an order, as long as it holds the orders in containers that
follow rule 1.

**Inside a map** that a program writes by hand two operations wrap on purpose, and no others:

- The product of the hash function is taken modulo 2^64: the number of the order as a `u64`
  times a constant `u64`. The place is given by its highest bits.
- The distance from one place to another is their difference as `u32`, modulo 2^32, and of it
  the lowest bits: `(a - b) & mask`. The number of places is a power of two, 2^k with k at most
  31, and `mask` is 2^k - 1, so this is the difference modulo the number of places.

**Results of a frame:** `answers`, `accepted`, `cash`, `traded` and the number
of open orders. `answers` is a `u64` that begins each frame with 0, and for each
answer `a` in order `answers = (answers *w 31) +w u64(a)`. The others are the
values after the frame.

**Last state:** `orders_count` and `orders_number` give the numbers of the
orders that must be open. For each of them in that order `number`, `price`,
`amount`. The program also makes sure that it has no other.

**What a message can hold.** Numbers of orders, prices and amounts are from 1 to
2^63 - 1, the amount of an `ADD` at most 10^17, so that every answer fits in an
`i64`. A program must do the right thing for every message in these limits, not
only for those of the generator.

**Any list of messages** can be given to the reference program, and it tells the
state after each one. This is what the test of METHOD.md, rule 3, compares with.
A list is a text with one message in a line, and the parts of a basket in their
order; lines that begin with `#` are skipped:

    ADD number price amount
    FILL number amount
    CANCEL number
    BASKET parts number amount number amount ...

| Argument of `orders_64` and `orders_4096` | Output |
| --- | --- |
| `replay LIST` | a line for each message: its place in the list from 1, the answer, `accepted`, `cash`, `traded`, the number of open orders, how many more fit, and a digest |
| `states LIST A B` | the complete state after each of the messages `A` to `B`, 8 bytes per value, lowest byte first: the answer, the five numbers above, then `number`, `price` and `amount` of each open order, by rising number |
| `right LIST` | the list without the wrong messages |
| `verify LIST` | the numbers of all and of wrong messages, or the first message that breaks the rules below |
| `messages SEED N` | as a list, the messages that the generator makes for a seed in `N` frames, and the ones that fill the book |

The digest begins anew for each message and is made as in the [common
part](README.md), from the same values as in `states` but without the answer. So
the state after every message of a long list can be compared by it, and `states`
shows all orders where a digest differs, or for a complete comparison
everywhere. The order in which a program lists its orders and its handles are not
in there; the test compares those with its own before the message. The test of the
programs ([`programs/common/book_steps.c`](../programs/common/book_steps.c)) has
the reference program inside and reads the same lists.

`reference/check.sh` makes these lists and replays them:

| List | What is in it |
| --- | --- |
| `limits` | right messages at each limit, `cash` of exactly 2^63 - 1 among them, and wrong ones just beyond |
| `cases` | every kind of wrong message at every point where it can fail, see below; in four lists by the number of parts |
| `seed` | 50,000 messages of the generator for each of the seeds 1 and 2 |

After each wrong message that `cases` is about, an order is changed and two are
cancelled, if there are any; the book is filled until one order more is refused,
and it goes back to the number of orders that it had. At the end of `cases`,
`limits` and `seed` the book loses some orders and is filled completely. How
often each wrong message occurs, for each of the two sizes:

| Wrong message | Reason | Empty book | Half full | Full |
| --- | --- | --- | --- | --- |
| `ADD` of a number that is there | 1 | cannot occur | 1 | 1 |
| `ADD` of one order too many | 2 | cannot occur | cannot occur | 1, and 1,070 after a change |
| `CANCEL` of an order that is not there | 3 | 1 | 1 | 1 |
| `FILL`: never added; product; sum with `cash`; too much | 3, 4, 4, 5 | 1, others cannot occur | 1 each | 1 each |
| `BASKET`, part 1 fails: never added; product; sum; too much | 3, 4, 4, 5 | 7, others cannot occur | 7 each | 7 each |
| `BASKET`, a later part fails: never added; product; sum; sum only with the parts before; too much | 3, 4, 4, 4, 5 | cannot occur | 84 each | 84 each |
| `BASKET`, a later part fails: used up by the part before it | 3 | cannot occur | 70 | 70 |

A basket has 2 to 8 parts, so there are 7 with a wrong first part and 28 with a
wrong later one. The 28 are made three times: the parts before take something
from other orders, use other orders up, or all take from one order, which is the
one of the wrong part if that is there. Where the part before uses the order up,
a wrong second part has no other part before it, so it is made once: 7 and 3
times 21. In an empty book no order is there, so every message but an `ADD`
fails for that reason at once.

[orders_lists.txt](orders_lists.txt) gives for each size and list the number of
messages, how many are wrong, and `cksum` of the list and of the output of
`replay`. In `limits` and `cases` the expected reason stands before each wrong
message, and the script compares it.

`verify LIST` compares complete states, field by field, inside the reference
program: a wrong message must leave the state as it was, and a second book that
gets only the right messages must give the same answers and the same state after
each. The script does this for every list. It also reads the complete `states`
with a separate program and compares them with `replay`, except for `cases` with
4,096 orders, where they would be more than 100 GB.

**What the messages are like.** In the measured frames about one in five is
wrong: most often an order that is not there, and about equally often a number
that is there already, a product that does not fit, a sum with `cash` that does
not fit, an amount that is too large, and a basket with one bad part. In the
measured million it is 200,163 messages for `orders_64` and 200,309 for
`orders_4096`. The bad part stands at any place, so up to seven parts before it
are right. The book fills up, is full for a while, in which an order too many is
one of the wrong messages, and empties a little: `orders_64` holds 46 to 64
orders after each measured frame, `orders_4096` 3,965 to 4,096.

**Build after a change:** the 31 in `answers` becomes 33, 35, 37 and so on.
