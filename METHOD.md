# How the languages are measured

Draft of 2026-12-30, open for comments. The last section holds proposals that
are not decided yet. It carries out the plan in
[chidoli-lang/chidoli#994](https://github.com/chidoli-lang/chidoli/issues/994).
One trial, on 2026-12-30, tested the method with three workloads. Its programs
and figures will not be used as results. No result is published yet.

## Question

Where is Chidoli strong and where is it weak, beside C, C++, Rust, Odin and Zig?
The answer feeds the work on Chidoli. There is no total score and no ranking.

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
2. **Practical settings.** The release build that users of the language normally
   choose. Chidoli keeps its checks here, since it has no build without them,
   and the page says so.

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

- Same input and number of steps, and the same algorithm. Only in `maps` and
  `orders` may the algorithm differ, as proposals 3 and 4 say. The input depends
  on a value read at the start, so that no compiler can compute the result.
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
| Compile time | without a cache of the program; and after a change of one constant in the main file |
| Size | the stripped executable, and what it links dynamically |
| Amount of code | tokens after the usual formatter, without shared parts; for information |

Reading the clock is the same call in every language, and its cost is reported.

## One measurement

1. 50 frames to warm up, then 1,000 measured frames, in one process.
2. Ten rounds. Each round runs every program once, in a new random order, so
   that heat and other slow changes hit all languages alike. The seed is kept.
3. The figure of a program is the median of its ten medians, with the lowest and
   highest beside it. The 99th percentile is treated the same way.
4. Before the programs of a round, a fixed C program runs. It is a control, not
   an entry. If the highest of its ten medians is more than 3% above the lowest,
   the machine was not steady and all rounds are repeated.
5. Two medians that differ by less than 5% of the smaller one are reported as
   not told apart by this method. That does not say that they are equal.

A run or a set of rounds is repeated at most twice. Every attempt is kept and
published with the reason for repeating. If the third one fails too, the result
is published as unsteady. The limits in 4 and 5 are first guesses; they are
settled before the programs are opened for improvements.

## The machine

**Main: a Linux laptop**, x86-64, 16 threads, 28 GB. **For reference: a Mac**
with Apple silicon. Results of the two are never put in one table.

Before a measurement on Linux, checked by the script and written to the result:

- mains power, performance profile, no other load;
- automatic updates stopped for the time of the measurement;
- each measured program bound to one fast core (builds are not), since the cores
  can differ;
- temperature and clock before and after each run. A run in which the clock fell
  by more than 5% is repeated after a pause.

A laptop is not a server: it has fewer cores and less cooling. The results speak
about one thread on such a machine, and the page says so.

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
  integers alike, also in indices, sizes and counters. Where wrapping is meant
  (random numbers, hash functions, checksums), the description of the workload
  names the operation, and every program wraps without a check.
- **Bounds:** every access to an element, by an index, a pointer or a SIMD load.
  A loop over the elements themselves needs no check where the language
  guarantees the range.
- **Use of a removed object:** a handle to a removed object finds nothing, also
  after its place was given to another object. How a program does that is free;
  no handle may become valid again within the run.

A check that the compiler can prove and leaves out still counts as made. For
each language and each check, a table says one or more of these: *language*,
*option* (which one), *by hand* (code of the program, with the functions the
compiler or the library offers for it), or *before the program runs* (the
compiler refuses the program). C and C++ do all three by hand, with the same
source for Clang and GCC. Odin has no option that checks overflow, so its
programs of this class check that by hand.

A test shows each entry of the table, with the options of the measurement. For a
check at run time, one executable must refuse a forbidden value that is only
known then, and accept a permitted one. For a check before the program runs, the
forbidden source must not compile, and its permitted counterpart must compile
and run.

The three checks cover the program's own code, with the pools and maps written
by hand in it. What happens inside a library, or inside a pool or map that
belongs to the language, can differ; the table has a row for each of these that
says which checks cover it, and a result where this differs says so. What a
language checks beyond the three, such as the depth of the stack, is listed
under the table. Its cost is part of the results and is not separated.

### 2. How "practical settings" are chosen

One fixed set of options for each language, chosen before anything is measured:
those that the language's own documentation gives for a fast release build. C
and C++ have no such documentation; there, the `Release` type of CMake is used,
a widely used build tool. The page names the checks that stay on in each.

| Language | Options | Source |
| --- | --- | --- |
| Chidoli | `chidoli build`, checks on | it has no other build |
| C, C++ | `-O3 -DNDEBUG` | [CMake](https://gitlab.kitware.com/cmake/cmake/-/raw/master/Modules/Compiler/GNU.cmake) |
| Rust | those of Cargo's release profile | [The Cargo Book](https://doc.rust-lang.org/cargo/reference/profiles.html) |
| Odin | `-o:speed`, bounds checks on | `odin build -help`, which warns of `-o:aggressive`; bounds checks are the default |
| Zig | `-Ofast`, checks off | [the language reference](https://ziglang.org/documentation/0.17.1/#Optimization-Mode) |

Three things are added, and nothing else:

- the processor of point 7;
- `-ffp-contract=off` for C and C++. Otherwise their compilers may join a
  multiplication and an addition into one step with one rounding, and the
  checksums would differ. Chidoli passes this option to its C compiler itself;
- `-std=c17` and `-std=c++20`, and the same C and C++ libraries for Clang and
  GCC.

The programs of the first class get the same options plus their checks: `-C
overflow-checks=on` for Rust and `-Osafe` in place of `-Ofast` for Zig.

The complete commands, as they ran, are published.

Programs use the standard library of their language and no other package. What
is missing there is written by hand and counted as code of the program.

### 3. What a frame is

The clock is read before and after one frame, in the same process. Outside the
measured time lie: making the input and the first state, which the description
of the workload lists with the room that may be reserved, the last digest over
all objects, and all output. Inside lie the work of the frame, memory that the
frame itself asks for and gives back, and adding the sums of the frame to the
checksum.

| Workload | One frame |
| --- | --- |
| `spawn` | of 160,000 objects a quarter is removed through handles and as many are created; then all are moved |
| `particles_columns` | one step of 1,000,000 particles |
| `maps` | with 100,000 keys: as many lookups, a quarter without a hit; a tenth of the values replaced; a tenth of the keys removed and put back; every value changed |
| `particles_lanes` | one step of 500,003 particles that bounce off two posts, written with SIMD types, or the compiler's own SIMD functions where its stable version has no types |
| `sprites` | 64,000 sprites move in a room with walls, are put into a list and drawn |
| `orders` | 1,000 messages, one in five of them wrong |

Before the programs are opened for improvements, one page per workload describes
the frame without naming a language: order of the steps, types, random numbers,
what counts toward the checksum, and the expected checksum. Every result that a
frame computes counts, such as each lookup without a hit and each refused
message.

`sprites` draws through a function written in C, the same object file for all
languages. It is called once per frame. Preparing its input counts as part of
the frame. Its share is measured in a separate run of each program and stated.

In `orders` all programs get the same messages, which keep the number of open
orders near the stated size. A wrong message must leave the book as it was; some
fail at once, some only after the first changes. **How** a program does that is
its own choice: check first, undo by hand, or, in Chidoli, an attempt, which
today copies the book before each message. The cost of that copy grows with the
book. So the workload has two sizes, 64 and 4,096 open orders, and both are
shown. The way that a program uses stands beside its figure.

### 4. What may differ in `maps`

The page says that this workload compares maps, not one algorithm. The rules:

- Each program uses the map of its standard library with the usual settings, in
  C++ `std::unordered_map`. The page names type, version and hash function.
- Before the first key, each map is asked for room for 100,000 keys in the way
  its library offers. What it then takes is written down. That it grows later is
  part of its result.
- **First table: usual maps**, with their usual hash functions. C has no map in
  its library, so it has no row here.
- **Second table: the same hash function**, which is the one built into
  Chidoli's map for these keys, given in the description of the workload with
  test values. A map qualifies if this is its own function or if it takes one
  from outside; the map of Odin does neither and has no row. C has a row here,
  with a map written by hand after the one of Chidoli, and the row says so. The
  page also says that the function was chosen because Chidoli's map takes no
  other.
- The checksum does not depend on the order in which a map gives its keys.
- Beside the first table stands what the documentation of each hash function
  says about keys chosen by an attacker. Some maps mix in a random number at
  each start, so their inner order differs between runs; all runs are kept.

### 5. How builds are repeated

- Measured is the time from the command to the finished executable, with the
  options of the practical settings only.
- **Without a cache of the program:** all caches are emptied, then an empty
  program is built once, since some compilers make parts of their own library at
  the first build on a machine and others bring them along. Then the program is
  built and timed. The time of the empty program is given beside it and is not
  part of the figure.
- **After a change:** the description of the workload names one number that
  changes the result but not the structure of the code. It is set to the next
  value of a fixed list, and the same command runs again with its caches. The
  new checksum shows that the change arrived.
- Ten rounds, each with all programs in a new random order. One round before
  them is not counted. Shown are the median, the lowest and the highest.
- Every build may use all cores.

### 6. How size and code are counted

- **Size:** the bytes of the executable file after `strip`, linked as the
  compiler does by itself. The dynamic libraries it needs (`ldd`, on the Mac
  `otool -L`) stand beside it with their names. Their bytes are not added, and
  the page says that this favors programs that use libraries of the system.
- **Amount of code:** the source as written, after the usual formatter, counted
  by a published script. A name, a keyword, a number, a string and an operator
  count as one each. Comments, brackets, commas, semicolons and line ends do
  not, since languages differ in them by habit. The script has a test for each
  language.
- Four numbers are given: the task itself, checks written by hand, pools and
  maps written by hand, and parts shared by all programs (clock, output, the
  drawing function). The page says what a language brings along instead.

### 7. Which instructions may be used

`x86-64-v3`, with the wide SIMD instructions (AVX2) that most x86-64 processors
of the last ten years have, for every language and in both classes. All the
compilers can be told so. `chidoli build` has no option for it; it calls the C
compiler named in `CC`, so `CC` names a script of two lines that adds
`-march=x86-64-v3`. That works with v0.4.0, and the page says so. On the Mac,
every compiler is told `apple-m1`, the first of these processors.

### 8. How long the programs are open

Proposals are accepted for 28 full days. These begin when all programs of all
languages, the descriptions, the scripts, the limits and the versions of the
compilers, Chidoli's too, are published and build in the checks of this
repository. The README gives the end as a time in UTC. Every proposal received
by then gets an answer. Then everything is frozen under one tag and measured
together. A later improvement is welcome at any time and counts from the next
measurement, in which all programs are measured again.
