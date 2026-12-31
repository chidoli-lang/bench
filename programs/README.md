# The programs

One directory per workload, with one main file per language. There are
[`particles_columns`](particles_columns), [`spawn`](spawn),
[`particles_lanes`](particles_lanes), [`sprites`](sprites), [`orders`](orders), which is built
with room for 64 orders as `orders_64` and for 4,096 as `orders_4096`, and `maps`, whose two
tables have the directories [`maps`](maps) and [`maps_same_hash`](maps_same_hash). **The maintainers have not
compared them or looked at a performance figure of them.** Their review by rule 8 of
[METHOD.md](../METHOD.md) has not begun; comments are welcome now.

    programs/build.sh WORKLOAD      builds its programs, with Chidoli v0.4.0
    programs/test.sh WORKLOAD       tests them, without measuring

`build.sh` names the compilers that it needs. In `out/programs/<workload>/` it
writes every command as it ran to `commands.txt`, with the calls of the C compiler
that Chidoli makes, and the versions and the
variables that can change a build to `versions.txt`. Both scripts run on Linux for every pull request
and every push to `main`, and on a Mac once a day.

## How they are written

- **One source for both classes.** The class "same checks" is chosen by options
  only. A check that a language or its library has is used from there. The others
  are in one place per language: [`common/checks.h`](common/checks.h) for C and
  C++, `add` and `mul` in [`common/run/run.odin`](common/run/run.odin) for Odin. In the
  practical class these are the plain operations. Comments `Counted as:` name the parts that are counted
  apart from the task ([the amount of code](../measure/README.md#the-amount-of-code)).
- **The way of the language.** In `particles_columns` the data by columns are a struct of arrays in C, of
  `std::vector` in C++ and of `Vec` in Rust, `std.MultiArrayList` in Zig, `#soa`
  in Odin and `soa` in Chidoli. The fields are the seven of the page. The form of
  each loop was chosen before any time was seen. The pools of `spawn` are below.
- **Clock and output are the same C functions for all**
  ([`common/run.h`](common/run.h)), in object files of their own, compiled by
  Clang. `bench_start` reads the clock at its end and `bench_stop` at its
  beginning. The time is computed there, so no program does it.

## How they are tested

A program is linked with one of two files. With `run_measure.c` it prints when
each frame began and how long it took, and the checksum. With `run_check.c` the reference program runs
beside it, and all bits of every result and of every value of the state are compared
after each of the 1,050 frames. A second run asks for the results only after the last
frame, as the measurement does, and compares all of them and the last state. The source and the options are the same, so the tested program
is the measured one. `test.sh` also tests that

- the times are numbers from 0 on, not all 0, no frame begins before the last one ended, and all
  frames together take at most about a second longer than the run. That is rough; `run_measure.c` is also tested alone with a
  clock of known times, and each must come out exactly;
- no result is given to the output functions in the measured time, or between frames when
  measured. A program that wrote to the screen by itself would show only if that
  got into its standard output;
- the result depends on `bias`: with two other values, three in `particles_lanes`, it is that of the reference
  program with them;
- numbers are rounded to nearest and very small ones are kept, when the program
  asks for `bias`, before and after each frame, and at the end;
- a pool finds, removes and goes through exactly the objects that are there, in
  3,531,622 steps that are the same for all languages (`common/pool_steps.c`). No
  handle finds or removes a removed object, also after its place was given away, and
  a full pool stops with a message;
- a map finds, replaces, removes, adds and changes exactly what is there: first in
  4,066,811 steps with keys that are there and keys that are not
  (`common/map_steps.c`), then in all operations of the 1,050 frames, lookup by lookup,
  and at the end key by key. With one key more than the room asked for it stops with a
  message, or it takes that key and 99,999 others, grows and keeps all;
- in the second table of `maps` each map gets the hash values of the page. Chidoli's
  function is taken from the C code that the compiler makes;
- in `sprites` the program draws exactly once in each frame, between the two readings of
  the clock, and always on the one screen that it opened. Every field of every
  rectangle in the list, in order, and all 15,360 pixels are compared after each of the 1,050
  frames ([`common/draw_check.h`](common/draw_check.h));
- in `orders` the book gives the right answer to each message of the seven lists of
  [the page](../workloads/orders.md), and a wrong message changes nothing in it; see below;
- the whole executable, also what no frame reaches, contains no instruction that
  joins a multiplication and an addition. Dynamic libraries are not read; no frame
  calls one in its source;
- with the largest `bias` that the workload allows each program runs to the end, and
  with one more those of the class "same checks" stop with a message about an
  overflow. In `particles_columns` it is `i + bias` of the last `i` that no longer
  fits, in `spawn` and `particles_lanes` the first step of `rng`, in
  `sprites` the `u32` that `rng` starts with. In `orders` no `bias` does that, since only the
  messages depend on it; the book gets a message with an amount beyond the limits of the
  page instead, of which 8 times does not fit, after one with an amount smaller by 1 that it must answer. In `maps` it is the `u32` of the last key that
  is not there.

## Who makes the checks in `particles_columns`

| Language | Integer overflow | Bounds | Removed objects |
| --- | --- | --- | --- |
| Chidoli | language | language | none in this workload |
| C | by hand: `add` | by hand: `at` | |
| C++ | by hand: `add` | option, for `[]`: `-D_GLIBCXX_ASSERTIONS` with libstdc++ (Linux), `-D_LIBCPP_HARDENING_MODE=_LIBCPP_HARDENING_MODE_FAST` with libc++ (Mac) | |
| Rust | option: `-C overflow-checks=on` | language | |
| Zig | option: `-Osafe` | option: `-Osafe` | |
| Odin | by hand: `run.add` | language | |

Only `bias` can make an operation overflow. The other operations on integers are
`i % 1024`, `i % 512` and `i % 4` with `i` from 0 on, and the counters of loops,
which stay below their limits; C, C++ and Odin have no check there. In the
practical class Chidoli keeps both checks, Rust and Odin keep the one for bounds,
and the others have none.

## The pools of `spawn`

Chidoli has a pool in the language and Odin one in its library, the
`Static_Handle_Map` of `core:container/handle_map`. The standard libraries of the
others have none, so theirs are written by hand: `pool.h`, `pool.hpp`, `pool.rs` and
`pool.zig`.

| | Chidoli | Odin | C, C++, Rust, Zig |
| --- | --- | --- | --- |
| The objects | side by side without gaps; one that is removed is replaced by the last | keep their places | keep their places |
| Going through all | the rows | every place, past the empty ones | every place, past the empty ones |
| A handle | pool, place and version, 12 bytes | place and version, 8 bytes | place and version, 8 bytes |
| A removed object | the version differs | the place in the object is 0; for the next one the version differs | the version differs |
| One object | 24 bytes, and 12 beside the objects | 32 bytes with its handle | 32 bytes with version and next free place |
| More objects than there is room | stops | reported; the program stops | stops; C++ throws and Zig returns an error, which ends the program |

The pools by hand have the simpler of the two forms, that of the library of Odin.
Each form has its price. A removal touches fewer places in memory where the objects
keep theirs. Going through all is easier in Chidoli: the objects are smaller and no
place has to be asked whether it is empty, even though none is after the creations.
Which one is faster here was not looked at. Rust and C++ let only the pool make a
handle; in C and Zig that is a rule for the programmer.

| Language | Integer overflow | Bounds | Removed objects |
| --- | --- | --- | --- |
| Chidoli | language | language | language |
| C | by hand: `add`, `mul`, `add_u32` | by hand: `at`, and the comparison in `pool_find` | by hand: `pool.h` |
| C++ | by hand: `add`, `mul`, `add_u32` | option, for `[]`, as above | by hand: `pool.hpp` |
| Rust | option, as above | language | by hand: `pool.rs` |
| Zig | option, as above | option, as above | by hand: `pool.zig` |
| Odin | by hand: `run.add`, `run.mul`; none inside its library, whose counters stay far below their limits here | language | library |

Not checked by hand are the counters of loops and `used + 1` in the pools, which
stay below the room. The versions are checked. The pools compare them in the
practical class too, since that is what a handle is for.

## The maps

First table, `maps`: the map of each standard library with its usual hash function.

| Language | Map | Hash function | Places after asking for 100,000 keys |
| --- | --- | --- | --- |
| Chidoli | `Map[i32, i64]` | the one of the page | 262,144 and rows side by side |
| C++ | `std::unordered_map` | `std::hash`: the key itself with both libraries | 107,897 (libstdc++), 100,003 (libc++) |
| Rust | `std::collections::HashMap` | `RandomState`: SipHash with a random number for each run | 131,072 |
| Zig | `std.AutoHashMapUnmanaged` | Wyhash | 131,072 |
| Odin | `map[i32]i64` | its own, with a number from the address of the map | 131,072; it doubles them while it gets its first keys |

C has no map in its library and no row. The map of Odin keeps a quarter of its places free, so
the 131,072 that it takes when asked are too few for 100,000 keys. It grows once before
the first frame, outside the measured time, and the frames use 262,144 places. No other
map grows, and none changes its number of places in the frames; the test compares the
numbers each time, but for Chidoli, which does not say it. Rust says only how many keys fit without growing.

What the documentation says about keys that an attacker chooses, so that many get the
same place:

| Language | Version | |
| --- | --- | --- |
| Chidoli | v0.4.0 | nothing; the function is fixed and simple, so such keys are easy to find |
| C++ | libstdc++ 15.2 | the standard lets a function mix in a secret number against this; this library gives the key itself for integers |
| Rust | 1.101.0 (`hashbrown` 0.17.1) | the function is chosen to resist such attacks and starts with a random number; now it is SipHash 1-3, which may change |
| Zig | 0.17.1 | nothing found in `hash_map.zig` and `hash/wyhash.zig` |
| Odin | dev-2026-12a | nothing found in `dynamic_map_internal.odin`; a comment there says that the number from the address goes in after the key is mixed |

The names of files and functions on this page are those of these versions; libc++ is
that of the Mac, see `versions.txt` of a build.

`hash.hpp`, `hash.rs` and `hash.zig` of a table say which map or hash function it has,
for the measured program and for its test.

Second table, `maps_same_hash`: the same function everywhere. Chidoli's program is the one of the
first table and is not built again.

| Language | Map | The place | Marks | Form |
| --- | --- | --- | --- | --- |
| Chidoli | its own | highest 18 bits | none | `h` |
| C | by hand: `table.h` | highest 18 bits | none | `h` |
| Odin | by hand: `table/table.odin` | highest 18 bits | none | `h` |
| C++, libstdc++ | `std::unordered_map` | remainder by 107,897 (`_Mod_range_hashing` in `bits/hashtable_policy.h`) | none; keys are compared | `r`, 64 bits |
| C++, libc++ | `std::unordered_map` | remainder by 100,003 (`__constrain_hash` in `__hash_table`) | the whole hash value | `r`, 64 bits |
| Rust | `HashMap` | lowest 17 bits (`h1` in `hashbrown`) | highest 7 bits, 16 at once on x86-64 and 8 on ARM | `r`, 64 bits |
| Zig | `std.HashMapUnmanaged` | lowest 17 bits (`hash & mask` in `hash_map.zig`) | highest 7 bits, one after the other | `r`, 64 bits |

The maps by hand are made after Chidoli's: keys and values in rows, and a table of twice
as many places or more with the numbers of the rows. The one of Odin keeps the checks of indices that the
language makes, also inside the map; in C the numbers inside it need none, since the
mask keeps every place in the table and the table holds only numbers of rows. Inside
all three, distances between places wrap on purpose, as the page of the workload says.

The documentation of the map of Zig advises to call `rehash` now and then when keys are
often removed and added, since removed ones leave traces. Here they do not pile up: the
test counts after the first keys and after each frame, and always 31,072 of the 131,072
places have neither a key nor a trace, which are all that the 100,000 keys leave. So it
is not called.

Zig also has `putAssumeCapacity`, which adds a key without asking whether there is
room. It is not used: the page lets every map grow, the maps of C++ and Rust ask as well,
and without checks it would write past the room instead of growing.

| Language | Integer overflow | Bounds | Missing keys |
| --- | --- | --- | --- |
| Chidoli | language | language | language |
| C | by hand: `add`, `mul`, `to_u32` | by hand: `at` | by hand: `table.h` |
| C++ | by hand: `add`, `mul`, `to_u32` | option, for `[]`, as above | library: `find` |
| Rust | option, as above; the conversion to `u32` by the library: `try_from` | language | library |
| Zig | option, as above | option, as above | library |
| Odin | by hand: `run.add`, `run.mul`, `run.to_u32` | language | library, or by hand: `table.odin` |

## The lanes of `particles_lanes`

All programs do eight particles at once, load and store by columns, and do the last
three one by one. Each particle is compared with both posts. In a group of eight both
velocities are always written, with the sign changed where the particle touches a
post; for the last three they are written only then.

| Language | Eight `f32` | Where from |
| --- | --- | --- |
| Chidoli | `f32x8`, `load8`, `store8`, `select` | language |
| C, C++ | `__attribute__((vector_size(32)))`, in `lanes.h` | GCC and Clang; the same source for both, and for both processors |
| Rust | `lanes.rs`: `__m256`, or two `float32x4_t` on the Mac | functions for each processor in the library (`std::arch`) |
| Zig | `@Vector(8, f32)` | language |
| Odin | `simd.f32x8` | language and library |

C and C++ have no such types in their stable standards; those of `<experimental/simd>`
in C++ are experimental, and not whole in every library. The types of Rust, `std::simd`, are not in
its stable version. So these use what their compilers offer, as METHOD.md says.

In the C code that Chidoli v0.4.0 makes, an `f32x8` is two vectors of four; in the other
programs for x86-64 it is one of eight. A compiler may join or split them. In the
builds for Linux of 2026-12-30 (GCC 15.2, Clang 21.1.8 and the versions of Rust, Zig
and Odin named in METHOD.md) the additions, multiplications and comparisons of the
groups take eight numbers at once in all programs but those of Chidoli, where they take
four. That is how this version is, and it is not changed for the comparison. The
registers of the Mac hold four.

| Language | Integer overflow | Bounds of a load or store of eight | Bounds of one element |
| --- | --- | --- | --- |
| Chidoli | language | language | language |
| C | by hand: `add`, `mul` | by hand: `at_lanes` | by hand: `at` |
| C++ | by hand: `add`, `mul` | by hand: `at_lanes` | option, for `[]`, as above |
| Rust | option, as above | library: `as_chunks_mut` gives arrays of eight, so no index is needed | language |
| Zig | option, as above | option, as above | option, as above |
| Odin | by hand: `run.add`, `run.mul` | language: the slice of eight elements | language |

Not checked by hand in C, C++ and Odin, since their range is certain with the fixed number
of 500,003 particles: `n - 8` is 499,995; the counter `i` goes in steps of 8 from 0 to
500,000 and then in steps of 1 to 500,003, so `i + 8` is at most 500,008; the counters
in `first_state`, `put_state` and `main` end at 500,003 and 1,050, and the one of the posts at 2;
`rng % m` has a constant `m` above 0. C++ and Odin go through the posts themselves,
without an index.

## The sprites and their list in `sprites`

All programs go over the sprites twice: first each one moves, then the list gets one
rectangle for each. The sprites lie side by side, each with all its fields, and none is
removed, so no pool is needed.

| Language | The list | A rectangle too many |
| --- | --- | --- |
| Chidoli | `List` in an arena | stops |
| C | by hand: `rects.h` | stops with checks |
| C++ | `std::vector`: `push_back` | grows |
| Rust | `Vec`: `extend` | grows |
| Zig | `std.ArrayList`: `appendAssumeCapacity` | stops with checks |
| Odin | `[dynamic]Rect`: `append` | grows; without memory it reports that, and the program stops |

Every list is made once with room for 64,000 rectangles and is emptied in each frame, so
none grows in the measured time. `sprites_draw` is one object file, compiled by Clang, for
all programs. The kinds of tiles are bytes with the values of an `enum` in C, an `enum` of
one byte in C++ and Odin, an `enum` in Rust and Zig, whose size the compiler chooses, and a
`union` in Chidoli, which always begins with four bytes for the kind.

| Language | Integer overflow | Bounds |
| --- | --- | --- |
| Chidoli | language | language |
| C | by hand: `add`, `mul`, `add_i32`, `sub_i32`, `to_u32` | by hand: `at` |
| C++ | by hand, the same | option, for `[]`, as above; no index where a loop goes over the elements |
| Rust | option, as above; the conversion to `u32` by the library: `try_from` | language |
| Zig | option, as above | option, as above |
| Odin | by hand: `run.add`, `run.mul`, `run.add_i32`, `run.sub_i32`, `run.to_u32` | language |

Not checked by hand in C, C++ and Odin, since their range is certain: the counters of
loops, which end at 64,000, 1,050 and 240; the index of a tile, where the row is from 0 to
11 and the column from 0 to 19 after the comparisons before it, so it is at most 239
(the access itself is checked); and `16 + rng % 128` and `16 + rng % 64`, at most 143.
The results to be given out are those from `frame + 1 - due` to `frame`, where `due` is 1 when
the state after every frame is compared, or 1,050 after
frame 1,049, so they begin at 0 or later. The sum that `sprites_draw` returns
is below 64,000 * 2^25 * 24,480, which is less than 2^56, so it also fits into an `i64`.
Shifts drop bits on purpose, as the page says.

No sprite ever comes to a place outside the room, since a wall runs all around and a sprite moves by one
pixel. So the comparisons with the edge of the room are made in each frame, but the
workload does not show whether one of them is wrong.

## The books of `orders`

| Language | The orders, found by their number | A wrong message |
| --- | --- | --- |
| Chidoli | `Map[i64, Order]` | an attempt for every message: the book is copied before it, and put back |
| C | by hand: `table.h`, made like the one of `maps_same_hash` | undone by hand |
| C++ | `std::unordered_map` | undone by hand |
| Rust | `HashMap` | undone by hand |
| Zig | `std.array_hash_map.Auto` | undone by hand |
| Odin | `map[i64]Order` | undone by hand |

Each map is asked for room for all orders before the first frame, and has its usual hash
function. No program gives handles: an order is found by its number only.

**Undone by hand** means the same in all five: an `ADD`, a `FILL` and a `CANCEL` are checked
before anything changes. The parts of a basket take from their orders one after another; if
one is wrong, those before it are given back. An order that is used up stays in the map with
the amount 0, counts as not open, and is removed when all parts are right. So a wrong message
never moves an order. An `ADD` looks for its number and its place in one search, with the function of
the library for that (`try_emplace`, `entry`, `getOrPut`, `map_entry`, and `put` in Chidoli); only a
full book is asked first. `cash` and `traded` are written at the end.

**Chidoli** has the attempt in the language, and METHOD.md names it as its way here. The
message changes the book as if it were right, and its error puts everything back. The copy is
made before every message, also before a right one, and grows with the book: the attempt asks for
2,120 bytes for 64 orders and 131,144 for 4,096. How much of that is copied depends on the
number of open orders.

The other map of Zig, `AutoHashMapUnmanaged`, which `maps` uses, gets slower when keys are
removed and added for long, as its documentation says, and here every order has a new number.
The one used here leaves no traces of removed keys. It was chosen for that reason, before any time
was seen. The number of each order in `table.h` is multiplied by 2^64 divided by the golden ratio,
and the highest bits of the product give the place.

**The test of the book.** `book_test.*` of each language has the same source of the book and
of the handling of messages as the measured program, and the same options. It gets the messages of
`common/book_steps.c`, which has the reference program inside, in a quicker form that
`reference/check.sh` compares with the usual one after each message of the lists:

- Every answer, and after every message `accepted`, `cash`, `traded` and the number of open orders,
  must be those of the reference program.
- All orders are compared after every message: with 64 orders field by field; with 4,096 field
  by field after each wrong message and at the end of a list, and after each right one by their number
  and a sum of 64 bits over all fields of all orders.
- After a wrong message the book must list the same orders in the same order as before it. Before
  and after it each number in the book must find its order, and the numbers of the message and every
  number that ever left the book must find what they find in the reference program. After a right
  message this is asked for its own numbers and the last 8 that left.
- A second book gets only the right messages. It must give the same answers, and after each wrong
  message and at the end it must hold and find the same orders as the first. So the first book goes on as
  if the wrong message had not been.
- Each list is played a second time. Then both books get the same series of messages after every
  wrong message, which only the first book got: up to 16 orders are cancelled and added again with
  their old numbers, new orders fill the book, it refuses one more and one that is there, and the new ones are
  cancelled. Everything is compared when the book is full and at the end of the series. So what a wrong
  message broke is seen before another one can hide it.
- At the end of each list everything is compared again, and both books get the same further messages:
  some orders are cancelled, so that 40 are free; for each n from 2 to 8, n orders are added again and one
  basket uses all of them up, for n up to 7 with two parts for the same order; then the book is filled and
  refuses one order more. In `limits` these baskets are refused, since `cash` is full, and all 35 orders
  stay.
- The 1,050,000 messages of the frames are played as well, with the parts of the baskets at the same
  places as when the workload is measured. Each answer is compared, not only the digest of a frame, and
  after each frame all of both books.
- For the overflow a program gets two orders with amounts beyond the limits of the page. 8 times the
  first is just below 2^63 and must be answered. The second is larger by 1, and the class "same
  checks" must stop in the multiplication of the answer.

`programs/faults.sh` tests this test. It puts each of the 32 errors for `orders` in [`faults.txt`](faults.txt) into a
copy of the programs with room for 64 orders, at least three in each language, and requires that the test
finds it in every program that has it, with the list of messages and by the comparison that `faults.txt`
names; a program that does not end or does not start is not an error found. They are: a step of the undoing left out, a sum written before the check or
changed by a refused message, an order moved by a wrong message, a place that is lost, and others. With
nothing changed the copy must pass. It runs for every pull request. Fifteen more
errors are for the test of forbidden values below, and the others for the other workloads, at
least one for each language of each workload that is in all its programs: a wrong operation, another order or rounding, a joined operation, an
element left out, a check left out, a place or a version of the pool or the map that is wrong, too little room, another
hash function, and a drawing at the wrong time. For these and `orders`, a test of one program or
list ends when it has said what the line expects.

| Language | Integer overflow of the program | An amount that does not fit | Bounds |
| --- | --- | --- | --- |
| Chidoli | language | `checked_mul`, `checked_add` | language |
| C | by hand: `add`, `mul` | functions of the compiler | by hand: `at`, `at_lanes` |
| C++ | by hand: `add`, `mul` | functions of the compiler | by hand for the parts of a basket: `at_lanes`; option, for `[]`, as above |
| Rust | option, as above | library: `checked_mul`, `checked_add` | language |
| Zig | option, as above | library: `std.math.mul`, `std.math.add` | option, as above |
| Odin | by hand: `run.add`, `run.mul` | functions of the compiler | language |

An amount that does not fit is a wrong message in both classes. Not checked by hand in C, C++ and
Odin, since the range is certain: `amount - p.amount` after the comparison before it, the counters of
parts, at most 8, and those of loops. Inside `table.h` the mask keeps every place in the table, and the table
holds only numbers of rows; it has room for at most 2^30 orders, so rows, places and their sums with 1
fit in 32 bits. Its hash function and the distance between two places wrap on purpose, as the page of
the workload says.

**Forbidden values, one by one.** `programs/build.sh guarantees && programs/test.sh guarantees`
gives each program permitted and forbidden numbers for every kind of computation, access and
request for room of the workloads: [guarantees.md](guarantees.md). `programs/edges.sh`, which
`programs/test.sh sprites` calls, takes away the walls at the edge of the room, so that the
comparisons with the edge decide where a sprite turns. Without any one of them it fails.

**Floating-point numbers, one way at a time.** `programs/floats.sh`, which `programs/test.sh` calls for
`particles_columns`, `particles_lanes` and `spawn`, gives the programs the inputs of
[workloads/floats.md](../workloads/floats.md) in place of their first state. All else stays: the
function that does a frame, the options and the number of particles. That page
says for each input which other way to compute changes its result: joined or rearranged operations, a
wider type, other rounding, very small numbers that become 0, or another comparison. The other workloads compute with integers only.

## Which instructions the compilers use

`programs/build.sh instructions && programs/build.sh instructions_base && programs/instructions.sh`
builds a small program, the same in each language, with the options of the measured ones, and reads the
machine code of five functions. It prints a table like this one and the commands that compile the source, also
those with which Chidoli calls the C compiler; `commands.txt` has all. The numbers say how many elements the widest instructions do at once. This
is Linux with Clang 21.1.8, GCC 15.2.0, Rust 1.101.0, Zig 0.17.1, Odin dev-2026-12a and Chidoli v0.4.0:

| Program | knows the processor | a loop over `f32` | a loop over `u32` | the type with eight `f32` |
| --- | --- | --- | --- | --- |
| C with Clang and GCC, C++ with Clang | yes | 8 | 8 | 8 |
| C++ with GCC, same checks | yes | 8 | **1** | 8 |
| C++ with GCC, practical | yes | 8 | 8 | 8 |
| Rust, Odin | yes | 8 | 8 | 8 |
| Zig | yes | **1** | **1** | 8 |
| Chidoli with Clang | yes | 8 | 8 | **4** |
| Chidoli with GCC | yes | 8 | **1** | **4** |

Where only a language stands, both classes and both compilers are alike. "Knows the processor" means
that the option is in the command and that two instructions are used that are new in `x86-64-v3` and
need no SIMD. A smaller number is a result and not an error of the option:

- Zig 0.16 and 0.17 run without the pass of LLVM that turns loops into SIMD instructions, on purpose,
  because of an error in LLVM: [the notes of 0.17](https://ziglang.org/download/0.17.0/release-notes.html)
  say so and expect it back in 0.18. They name no option for it. `@Vector` is not concerned.
- Chidoli v0.4.0 does the work of an `f32x8` in two halves with registers of 128 bits.

The results page repeats this table. What a small program shows need not hold for each loop of a measured
one. The programs differ where the languages do: who checks an index, and whether several slices are known
to be of one length. That can decide whether a compiler does several elements at once.

`instructions_base` is built for the oldest processors, `x86-64` and on the Mac `generic`, and must show
none of the instructions that need the option, so the script can tell the difference. Rust has other code
for the eight `f32` there, since `lanes.rs` needs AVX2. On the Mac the registers have 128 bits, and the
instruction that shows the processor, `eor3`, is a SIMD one. All programs but that of Zig get it from a
loop, since Chidoli v0.4.0 has no type with several whole numbers; a compiler that left the loop as it is would
fail there and not pass. Of AVX-512 and SVE the script looks for the registers and the usual instructions,
not for all.
