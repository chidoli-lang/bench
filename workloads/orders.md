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
| `messages SEED N` | the messages that the generator makes for a seed in `N` frames, as a list |

The digest begins anew for each message and is made as in the [common
part](README.md), from the same values as in `states` but without the answer. So
the state after every message of a long list can be compared by it, and `states`
shows all orders where a digest differs, or for a complete comparison
everywhere. A program under test prints the same. The order in which it lists
its orders and its handles are not in there; the test compares those with its
own before the message.

`reference/check.sh` makes these lists and replays them:

| List | What is in it |
| --- | --- |
| `limits` | right messages at each limit, `cash` of exactly 2^63 - 1 among them, and wrong ones just beyond |
| `cases` | with an empty, a half full and a full book: every kind of wrong message, and baskets of 2 to 8 parts that fail at every part, for every reason, after parts that took something from other orders, used other orders up, or took from the same order. After each the book is filled until one order more is refused, and emptied again. Before each stands the expected reason. |
| `seed` | 50,000 messages of the generator for each of the seeds 1 and 2 |

In an empty book only the first part of a basket can fail, and only since its
order is not there, so that is the only case of a basket there.
[orders_lists.txt](orders_lists.txt) gives for each size and list the number of
messages, how many are wrong, and `cksum` of the list and of the output of
`replay`. The script also makes sure that each reason is the expected one, that
no wrong message changes the state, and that without the wrong messages all
others have the same answers and states.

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
