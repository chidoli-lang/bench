# What the programs of the class "same checks" guarantee

Rule 1 of [METHOD.md](../METHOD.md) asks for this page: who makes each check, which
test shows it, and why the rest needs none. The numbers are those of
[guarantees.txt](guarantees.txt); `programs/guarantees.sh` runs them. One executable
gets a permitted and a forbidden value from outside. It is built with the options of
the measured programs and calls their functions where they have some of their own.

## Who checks

| Language | Overflow | Index, also of a SIMD load | Too much room |
| --- | --- | --- | --- |
| C | by hand (`common/checks.h`) | by hand (`common/checks.h`) | by hand and `calloc` |
| C++ | by hand (`common/checks.h`) | option (`_GLIBCXX_ASSERTIONS`, on a Mac the hardening of libc++); SIMD loads and parts of a list by hand | library; for a map (`common/room.hpp`) and the pool (`spawn/pool.hpp`) by hand |
| Rust | option (`overflow-checks`); a conversion to `u32` by the library (`try_from`) | language | library; for the pool the type |
| Zig | option (`-Osafe`) | option (`-Osafe`) | library; for the pool and the map of `maps` the type |
| Odin | by hand (`common/run/run.odin`) | language | library; for columns (`run.make_columns`) and the table of `maps_same_hash` by hand; for the pool the type |
| Chidoli | language | language | language |

A handle to a removed object, a key that is not there, a full pool or map and the state
after a refusal have tests of their own, the same for all languages:
`common/pool_steps.c`, `common/map_steps.c` and `common/book_steps.c`.

In the class "practical" these stay on. The test asks for all of them there too:

- everything in Chidoli, which has one program for both classes;
- the index in Rust and Odin;
- too much room, by the library and by hand, in all languages; in Zig without the overflow in
  the number of bytes, so there the test does not ask;
- the conversion to `u32` in Rust.

The other checks by hand in `checks.h` and `run.odin`, and those of an option, are off.

## Two gaps in libraries

The test found them. No measured program asks for such a number, but rule 1 is about what
a caller can observe, so there is now a check in front of the call.

- `reserve` of a C++ map, built by GCC with its library, gives no room and no error for the
  largest number: it turns the number into a floating-point one and back.
- `make(#soa[]T, n)` of Odin gives an empty list and no error for an `n` below 0.

## What a type refuses

The room of the pool in Rust and Zig, and that of the map of `maps` in Zig, is a `u32`; in Odin
the room of the pool is part of its type. So a forbidden number does not get as far as a
running program. The test compiles each file of [guarantees/room](guarantees/room) twice
with the options of each class: with 100, and then the program must find room for 100
objects; and with a number that the type does not have, and then the compiler must refuse
it for this reason.

## The attempt in Chidoli

`orders` in Chidoli makes an attempt for each message, which copies the book into an arena.
Cases 54 and 55 call the measured function with both books: with the room of the measured
program each message gets its answer, also the one that the full book refuses; with one
byte less the program stops.

## The edge of the room in `sprites`

`programs/edges.sh` leaves out one comparison at a time. A sprite moves by at most one pixel, so
`x == 160` in place of `x >= 160` would be the same program, and the test does not tell them
apart.

## What has no test, and why

A computation or an access is left out where its range is certain:

- **Counters of loops**, and what counts the elements of a list with a fixed number of
  them. They end at the length, far below the largest number. C, C++ and Odin do not
  check them; the other languages do so anyway.
- **`-` after a comparison** in `orders`: an amount is taken away only if it is not larger
  than what is left. `frame + 1 - due`, where `due` is at most `frame + 1`. In C, C++ and
  Odin these have no check (2 and 13).
- **Conversions of a remainder**, such as `16 + rng % 128`, `i % 4` and `i % 16`, and of
  `x / 8` after `x < 0` was refused.
- **Divisions**: the divisor is a constant other than 0 and -1, or `s + 1` with `s > 0`.
- **The exchange of two elements** in the other languages than Rust (37, 38), which has a
  function for it: they do it with the index of 21, 22 and 36.
- **Loops over the elements themselves**, also over several lists at once in Rust and Zig
  and over the parts of eight in the SIMD program in Rust, which gets no index at all (29,
  30). Rust and Zig read the text of the room this way (28), and Rust fills its columns so.
- **Inside the tables by hand in C**: a mask keeps each place inside, and the table holds
  only numbers of rows that are there. In Odin the language checks them.
- **Inside the pool of C++ and Rust, and in loops over all objects**: a place comes from
  the pool or was compared with the number of places (34).
- **Versions in the library's pool of Odin** (7): it does not check them. A place is used
  at most 264 times in a run, and the version has 32 bits.
- **Lists that grow** in C++, Rust and Odin have no "one too many" (46); line 47 shows that
  they take it and lose nothing.

Where wrapping is meant, the page of the workload names the operation.
