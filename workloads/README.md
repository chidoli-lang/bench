# The workloads

One page describes each workload without naming a language, so that every
program does the same work:
[`spawn`](spawn.md), [`particles_columns`](particles_columns.md),
[`maps`](maps.md), [`particles_lanes`](particles_lanes.md),
[`sprites`](sprites.md) and [`orders`](orders.md). How they are measured is in
[METHOD.md](../METHOD.md). If a page and a reference program differ, that is an
error of this repository; please open an issue.

## Common to all

**A run** makes the first state and then does 1,050 frames, numbered from 0. The
first 50 warm up, the others are measured.

**Types.** `i32` and `i64` are signed, `u8`, `u32` and `u64` unsigned integers,
`f32` and `f64` floating-point numbers. A page gives the type of each value.
Indices may have any integer type that is wide enough. `/` and `%` of integers
are used on numbers from 0 on only. `f32(n)` is the nearest `f32`. A constant
such as `0.016` is the nearest number of the type that the operation has.
Everything about floating-point numbers is in rule 9 of METHOD.md.

**Wrapping.** Where a page writes `+w`, `-w` or `*w`, the result is taken modulo
2^32 or 2^64, by the type, and nothing is checked. Every other operation of
integers never overflows with the given input; the programs with checks check
it.

**`bias`.** At its start each program reads the clock of the frames once. `bias`
is 1 if the time is negative and 0 otherwise, so it is always 0, but no compiler
can know that. Each page says where it is added.

**Results and checksum.** A frame has results, which the page lists. The program
keeps them, for example in an array made before the first frame; that belongs to
the measured time. After the last frame, outside the measured time, the digest
is made of

1. the results of all 1,050 frames, in their order,
2. the last state, in the order that the page gives.

The digest `d` is a `u64` and begins with 14695981039346656037. For each value,
`d = (d xor v) *w 1099511628211`, where `v` is a `u64`: a signed integer as
its 64-bit two's complement, an unsigned one as it is, an `f32` or `f64` as its
bits, the upper half 0 for an `f32`. The program prints the times of the frames
and then `d` as a decimal number. The expected ones are in
[checksums.txt](checksums.txt).

**Room.** Each page says for how many elements a program may ask before the
first frame. Room that a frame needs for itself only may be kept from frame to
frame or asked for anew; the page then says that this is free.

**Free to choose** is everything that a page does not fix: how the data lie in
memory, in which order independent elements are visited, how the work is divided
into functions, and which instructions are used. One thread does all of it.

**The number for the build after a change** is the one that a page names for the
measurement of compile time (rule 5).

## Reference programs

[`reference/`](../reference) holds one simple program in C for each workload.
They are made to be right, not fast: `maps` uses no map, `spawn` no pool, and
`orders` copies the whole book for each message. They are never measured.

    reference/build.sh        builds them and compares the checksums
    reference/build.sh -s     the same, with a stop at undefined behavior
    out/reference/spawn trace      prints the digest of the state after each frame
    out/reference/spawn state 3    writes the state after 3 frames, 8 bytes per
                                   value, lowest byte first

The correctness run of a program (METHOD.md) compares its results with them:
`trace` finds the first frame that differs, `state` the value. The digest in
`trace` begins anew for each frame and holds the state only.

Each checksum was found by two programs written separately: the reference
program and one in Chidoli, for `orders` one in a scripting language that checks
each message before it changes anything.
