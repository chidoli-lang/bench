# How the languages are measured

Draft of 2026-12-30, open for comments. It carries out the plan in
[chidoli-lang/chidoli#994](https://github.com/chidoli-lang/chidoli/issues/994). One
trial has been run to test the method; no result is published yet.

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

A difference between Clang and GCC in the same C program shows how much of a
gap can come from the back end rather than from the language.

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
| Compile time | from nothing, and after a change in one place |
| Size | the stripped executable, and what it links dynamically |
| Amount of code | tokens after the usual formatter, without shared parts; for information |

Reading the clock is the same call in every language, and its cost is reported.

## One measurement

1. 50 frames to warm up, then 1,000 measured frames, in one process.
2. Ten rounds. Each round runs every program once, in a new random order, so
   that heat and other slow changes hit all languages alike. The seed is kept.
3. The figure of a program is the median of its ten medians, with the lowest
   and highest beside it. The 99th percentile is treated the same way.
4. The first program of each round is a fixed C program. If it differs by more
   than 3% between rounds, the machine was not steady and the whole measurement
   is repeated.
5. Differences below 5% are called equal: the place of a loop in memory alone
   can cause that much.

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

## Open

1. Which instructions may the compilers use: those that every x86-64 has, or
   those of the last ten years (`x86-64-v3`)? Proposal: `x86-64-v3` for all,
   if every one of the compilers can be told so.
2. How long are the programs open for improvements before the first published
   measurement? Proposal in #994: four weeks.
