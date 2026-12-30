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

**Results of a frame:** `answers`, `accepted`, `cash`, `traded` and the number
of open orders. `answers` is a `u64` that begins each frame with 0, and for each
answer `a` in order `answers = (answers *w 31) +w u64(a)`. The others are the
values after the frame.

**Last state:** `orders_count` and `orders_number` give the numbers of the
orders that must be open. For each of them in that order `number`, `price`,
`amount`. The program also makes sure that it has no other.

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
