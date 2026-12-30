# How the languages are measured

Draft of 2026-12-30, open for comments. The last section holds proposals
that are not decided yet. It carries out the plan in
[chidoli-lang/chidoli#994](https://github.com/chidoli-lang/chidoli/issues/994). One
trial, on 2026-12-30, tested the method with three workloads. Its programs and
figures will not be used as results. No result is published yet.

## Question

Where is Chidoli strong and where is it weak, beside C, C++, Rust, Odin and
Zig? The answer feeds the work on Chidoli. There is no total score and no
ranking.

## Languages and compilers

One version each, written down with every result. For the trial, on Linux:

| Language | Compiler | Notes |
| --- | --- | --- |
| Chidoli | the latest accepted version | once with Clang and once with GCC behind it |
| C, C++ | Clang 21.1.8 and GCC 15.2 | both, since the back end alone makes a difference |
| Rust | 1.101.0 | |
| Odin | dev-2026-12a | |
| Zig | 0.17.1 | |

A difference between Clang and GCC in the same C program shows how much the
choice of the compiler alone can change.

## Two classes

They never share a table.

1. **Same checks.** Integer overflow, bounds and use of a removed object are
   checked in every program. For each language and check, a table says who does
   it: the language, an option, or code written by hand.
2. **Practical settings.** The release build that users of the language
   normally choose. Chidoli keeps its checks here, since it has no build
   without them, and the page says so.

## Programs

| Step | Workload | What it shows |
| --- | --- | --- |
| Trial | `spawn` | creating and removing objects |
| Trial | `particles_columns` | the same field of many objects, side by side in memory |
| Trial | `maps` | hash maps: once the usual map of each language, once the same hash function everywhere |
| Then | `particles_lanes` | SIMD |
| Then | `sprites` | a piece of game code |
| Then | `orders` | messages that change an order book, some of them wrong: closer to work on a server |

The first five exist for Chidoli and C in the main repository. Rules for all:

- Same algorithm, input and number of steps. The input depends on a value read
  at the start, so that no compiler can compute the result.
- Each program prints a checksum of all its results. Different checksums make
  the run invalid.
- Written as users of the language would write it, with its own features.
- No program is tuned after results are seen, unless every language gets the
  same chance.

## What is measured

| Measure | How |
| --- | --- |
| Speed | the time of each frame: median and 99th percentile |
| Memory | largest resident memory of the process |
| Compile time | from nothing: no cache of an earlier build; and after a change of one constant in the main file |
| Size | the stripped executable, and what it links dynamically |
| Amount of code | tokens after the usual formatter, without shared parts; for information |

Reading the clock is the same call in every language, and its cost is reported.

## One measurement

1. 50 frames to warm up, then 1,000 measured frames, in one process.
2. Ten rounds. Each round runs every program once, in a new random order, so
   that heat and other slow changes hit all languages alike. The seed is kept.
3. The figure of a program is the median of its ten medians, with the lowest
   and highest beside it. The 99th percentile is treated the same way.
4. Before the programs of a round, a fixed C program runs. It is a control, not
   an entry. If the highest of its ten medians is more than 3% above the lowest,
   the machine was not steady and all rounds are repeated.
5. Two medians that differ by less than 5% of the smaller one are reported as
   not told apart by this method. That does not say that they are equal.

The limits in 4 and 5 are first guesses, to be settled before the first
published measurement.

## The machine

**Main: a Linux laptop**, x86-64, 16 threads, 28 GB. **For reference: a Mac**
with Apple silicon. Results of the two are never put in one table.

Before a measurement on Linux, checked by the script and written to the result:

- mains power, performance profile, no other load;
- automatic updates stopped for the time of the measurement;
- the program bound to one fast core, since the cores can differ;
- temperature and clock before and after each run. A run in which the clock
  fell by more than 5% is repeated after a pause.

A laptop is not a server: it has fewer cores and less cooling. The results
speak about one thread on such a machine, and the page says so.

## What is published

Sources, versions, options, machine, date, raw data and the command to repeat
it. Bad results for Chidoli are published like the others. Corrections are
accepted later, and older results stay readable.

## Proposals for the open points

Eight points must be settled before the first published measurement. These are
the proposals.

### 1. What "same checks" means

A program of the first class stops, or refuses the operation, in these cases:

- **Integer overflow:** `+`, `-`, `*` and negation, of signed and unsigned
  integers alike, wherever the program counts or computes an amount. Where
  wrapping is meant (random numbers, hash functions, checksums) every program
  says so with the wrapping operation of its language and checks nothing.
- **Bounds:** every access by an index. A loop over the elements themselves
  needs no check.
- **Use of a removed object:** a handle to a removed object finds nothing, also
  after its place was given to another object. So a place carries a count of its
  uses, called a generation, and the handle carries it too.

A check that the compiler can prove and leaves out still counts as made. For
each language and each check, a table says one of these: *language*, *option*
(which one), *by hand*, or *before the program runs* (the compiler refuses the
program). Checks by hand are written the same way with Clang and GCC. Odin has
no option that checks overflow, so its programs of this class check by hand.
C and C++ do all three by hand.

A small test program for each entry of the table does the forbidden thing and
must be stopped or refused; the build fails otherwise. What a language checks
beyond these three, such as the depth of the stack or races between threads, is
listed under the table in words. It is not measured.

### 2. How "practical settings" are chosen

The options that the language's own documentation gives for a fast release
build. C and C++ have no such documentation; there, the `Release` type of CMake
is used, a widely used build tool.

| Language | Options | Source |
| --- | --- | --- |
| Chidoli | `chidoli build`, checks on | it has no other build |
| C, C++ | `-O3 -DNDEBUG` | [CMake](https://gitlab.kitware.com/cmake/cmake/-/raw/master/Modules/Compiler/GNU.cmake) |
| Rust | those of Cargo's release profile | [The Cargo Book](https://doc.rust-lang.org/cargo/reference/profiles.html) |
| Odin | `-o:speed`, bounds checks on | `odin build -help`, which warns of `-o:aggressive`; bounds checks are the default |
| Zig | `-Ofast`, checks off | [the language reference](https://ziglang.org/documentation/0.17.1/#Optimization-Mode) |

Two options are added, and nothing else:

- the processor of point 7;
- `-ffp-contract=off` for C and C++. Otherwise their compilers may join a
  multiplication and an addition into one step with one rounding, and the
  checksums would differ.

The programs of the first class get the same options plus their checks:
`-C overflow-checks=on` for Rust and `-Osafe` in place of `-Ofast` for Zig.

Programs use the standard library of their language and no other package. What
is missing there is written by hand and counted as code of the program.

### 3. What a frame is

The clock is read before and after one frame, in the same process. Outside the
measured time lie: making the input, the first allocation, the last digest over
all objects, and all output. Inside lie the work of the frame, memory that the
frame itself asks for and gives back, and adding the sums of the frame to the
checksum.

| Workload | One frame |
| --- | --- |
| `spawn` | of 160,000 objects a quarter is removed through handles and as many are created; then all are moved |
| `particles_columns` | one step of 1,000,000 particles |
| `maps` | with 100,000 keys: as many lookups, a quarter without a hit; a tenth of the values replaced; a tenth of the keys removed and put back; every value changed |
| `particles_lanes` | one step of 500,003 particles that bounce off two posts, written with SIMD types where the language has them |
| `sprites` | 64,000 sprites move in a room with walls, are put into a list and drawn |
| `orders` | 1,000 messages, one in five of them wrong |

`sprites` draws through a function written in C, the same object file for all
languages. Its share of the frame is measured once and stated.

In `orders` a wrong message must leave the book as it was. **How** a program
does that is its own choice: check first, undo by hand, or, in Chidoli, an
attempt, which today copies the book before each message. The cost of that copy
grows with the book. So the workload has two sizes, 64 and 4,096 open orders, and both
are shown.

### 4. What may differ in `maps`

The page says that this workload compares maps, not one algorithm. The rules:

- Each program uses the map of its standard library, in C++
  `std::unordered_map`. C has none; its map is written by hand after the one of
  Chidoli, and its row says so.
- Before the first key, each map is asked for room for 100,000 keys in the way
  its library offers.
- One table shows each map with its usual hash function, a second one with the
  same hash function everywhere. A map that takes no hash function from outside
  (Odin) has no row in the second.
- The checksum does not depend on the order in which a map gives its keys.
- A sentence beside the first table says which of the usual functions protect
  against keys chosen by an attacker, since that costs time.

### 5. How builds are repeated

- Measured is the time from the command to the finished executable.
- **From nothing:** all caches are emptied, then an empty program is built once,
  so that parts of the language's own library that are made only once per
  machine are there. Then the program is built and timed.
- **After a change:** one constant in the main file gets a value not used
  before, and the same command runs again, with its caches.
- Ten rounds, each with all programs in a new random order. One round before
  them is not counted. Shown are the median, the lowest and the highest.
- All cores may be used, since the build decides that itself.

Both classes are built; the tables show the practical settings.

### 6. How size and code are counted

- **Size:** the bytes of the executable after `strip`, linked as the compiler
  does by itself. The dynamic libraries that `ldd` lists stand beside it with
  their names. Their bytes are not added, since programs share them.
- **Amount of code:** the source after the usual formatter, counted by one
  script for all languages. A name, a keyword, a number, a string and an
  operator count as one each. Comments, brackets, commas, semicolons and line
  ends do not count, since languages differ in them by habit.
- **Shared parts** are not counted: reading the clock, printing the times, and
  the C function that draws. Checks, pools and maps written by hand are counted,
  and their part is shown as a number of its own.

### 7. Which instructions may be used

`x86-64-v3`, which processors have had for about ten years, for every language
and in both classes. All the compilers can be told so. `chidoli build` has no
option for it; it calls the C compiler named in `CC`, so `CC` names a script of
two lines that adds `-march=x86-64-v3`. The page says so. On the Mac each
compiler uses the processor it chooses by itself, which is written down.

### 8. How long the programs are open

Four weeks, from the day on which all programs of all languages are published
and build in the checks of this repository. The README names the last day.
Then the programs are frozen and measured together. A later improvement is
welcome at any time and counts from the next measurement, in which all programs
are measured again.
