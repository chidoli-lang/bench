# How the languages are measured

Rules of 2026-12-30, rule 8 of 2026-12-31, open for comments. Fairness, repeatability and reliable
figures come first, whatever they mean for Chidoli. The rules carry out the plan
in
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
  `orders` may the algorithm differ, as rules 3 and 4 say. The input depends
  on a value that a function compiled separately gives at the start, so that no
  compiler can compute the result.
- Each program prints a checksum of all its results. A checksum that differs
  from the expected one makes the run invalid. A checksum alone can hide an
  error, so each program also passes a correctness run without a clock, with the
  source and options of the measurement, that compares the single results.
- Written as users of the language would write it, with its own features.
- No program is tuned after results are seen, unless every language gets the
  same chance.

## What is measured

| Measure | How |
| --- | --- |
| Speed | the time of each frame: median and 99th percentile |
| Memory | largest resident memory of the process: `ru_maxrss` of `getrusage` at its end, turned into bytes (Linux gives units of 1,024 bytes, the Mac gives bytes) |
| Compile time | without a cache of the program; and after a change of one constant in the source of the program |
| Size | the stripped executable, and what it links dynamically |
| Amount of code | tokens after the usual formatter; for information |

Reading the clock is the same call in every language, and its cost is reported.

## One measurement

1. 50 frames to warm up, then 1,000 measured frames, in one process.
2. Before the first round of each attempt comes a **warm-up**: the control (5.)
   runs again and again for two minutes, with the second program beside it, so
   that the processor is about as warm in the first round as in the later ones.
   Otherwise the first programs of that round would meet a cold processor, and
   those after them one whose cooling has not yet caught up. These runs are in no
   figure and no limit holds for them, but they are published.
3. Ten rounds. Each round runs every program once, in a new random order, so
   that heat and other slow changes hit all languages alike. The seed is kept.
4. The figure of a program is the median of its ten medians, with the lowest and
   highest beside it. The 99th percentile of the ten runs, and the memory, are
   treated the same way. The median of an even number of values is the mean of
   the two in the middle. The 99th percentile of 1,000 frames is the 990th in
   rising order.
5. Before the programs of a round, a fixed C program runs for about a second. It
   is a control, not an entry. Its median in every round must lie within 3% of
   the reference, so that a slow decline over all rounds shows too. The
   reference is the median of its ten medians with the second program running,
   at the pause accepted in the test of the machine (next section).
6. Two programs count as told apart only if their figures differ by more than 5%
   of the smaller one **and** the same one is faster in each of the ten rounds.
   Otherwise the page says that this method does not tell them apart. That does
   not say that they are equal.

**Which attempt counts.** Before the first run, the frozen tag, the machine, the
seeds and all limits are published. If the control or one single run breaks a
limit, here or in the next section, the whole attempt is unsteady, and all
rounds of all programs are repeated, at most twice. No single run and no single
program is ever repeated or left out alone, since that would remove the slow
runs of just that program. The first complete steady attempt is the result, and
no other follows it. If the third one is unsteady too, it is published as
unsteady. Every attempt that was begun is published, also one that was broken
off, with the reason. Another measurement needs an error that is named and
corrected, or is a new comparison; the earlier result stays.

The limits here and in the next section are first guesses. They are settled
before the programs are reviewed (rule 8).

## The machine

**Main: a Linux laptop**, x86-64, 16 threads, 28 GB. **For reference: a Mac**
with Apple silicon. Results of the two are never put in one table.

Before a measurement on Linux, checked by the script and written to the result:

- mains power, performance profile, no other load;
- automatic updates stopped for the time of the measurement;
- each measured program bound to one fast core (builds are not), since the cores
  can differ.

The Mac lets nobody bind a program to a core, and may move it to a slower one.
So the script writes down for each run which share of its time it was on the
fast cores, as the system counts it for the whole program, the frames before the
measured ones included.

**During every run**, a second program on another core writes down, with the
time from the clock that the frames use:

- the clock rate of the measured core;
- the temperature of the processor;
- how often or how long the processor was slowed down by heat or by a power
  limit, where the system reports it.

So a slow frame can be set beside what the processor did at that moment. The
same values are read once before and once after each run. All samples are
published, with the kernel, the driver, the name of each sensor and file, the
unit, and whether a value is measured or estimated.

| Machine | Clock rate | Temperature | Slowed down |
| --- | --- | --- | --- |
| Linux laptop | `cpuinfo_avg_freq`, an average that the kernel takes from counters of the processor | `k10temp`, `Tctl`: the value that the cooling is steered by, not exactly the temperature of the chip | not reported |
| Mac | not reported during a run without administrator rights; for each run the mean on the fast cores, from the cycles and the time that the system counts for the program | not reported without them | only for the whole system: a warning (`pmset -g therm`) and the thermal pressure, from 0, nominal, to 4 |

What a system does not report is "not recorded" in the result, never "did not
happen". That heat or a power limit slowed the processor is only said where the
system says so. Elsewhere the page gives the change of the clock rate and calls
its cause unknown.

**Limits.** An attempt is unsteady if, in the measured frames of any run,

- a reported count or duration of slowing down grows, or the warning of the Mac
  appears, or its thermal pressure is above nominal or not recorded;
- the median clock rate is more than 5% below the median of all recorded run
  medians of the same program in this attempt. Each program is compared with
  itself, since some instructions lower the clock rate by their nature; that is
  part of the result.

On the Mac an attempt is also unsteady if any run was on the fast cores for less
than 80% of its time, or if that share is not known. This holds for the control
too.

Where the clock rate is available, a run needs at least five samples of it in
its measured frames. With fewer, the clock rate of that run is "not recorded",
and a program with fewer than nine recorded runs makes the attempt unsteady.
Where it is not available during a run, neither rule about the clock rate
applies. The page shows for each program the clock rate and the temperature,
lowest, median and highest.

**Test of the machine.** Reading these values must not change the figures.
Before each measurement the control runs ten times with and ten times without
the second program, in random order, after a warm-up like that of an attempt,
since the reference would else be that of a cold processor. The pause between
samples is 10 ms; if the medians differ by more than 1%, the test is repeated
with 20 ms. If that fails too, nothing is measured until the cause is found. All
tests are published.

A laptop is not a server: it has fewer cores and less cooling. The results speak
about one thread on such a machine, and the page says so.

## What is published

Sources, versions, options, machine, date, raw data and the command to repeat
it. Bad results for Chidoli are published like the others. Corrections are
accepted later, and older results stay readable.

## Rules in detail

These rules were settled before the first published measurement.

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
compiler refuses the program). C and C++ may use the functions of the compiler
and the library or code of their own, with the same source for Clang and GCC.
Odin has no option that checks overflow, so its programs of this class check
that by hand.

Tests show that the table is true. They cover every kind of access, computation
and allocation that the measured program uses, SIMD and pointers included, and
call the same functions with the same types and options. A list says for each
kind which test covers it, or why its range is certain. An option alone is no
proof. For a check at run time, one executable must refuse a forbidden value
that is only known then, and accept a permitted one. For a check before the
program runs, the forbidden source must not compile, and its permitted
counterpart must compile and run.

**Libraries and code written by hand give the same guarantees.** What counts is
what a caller can observe, not how the inside is built. For every pool, map and
list, whether it comes from a library, belongs to the language or is written by
hand:

- a lookup of a key that is not there answers "not there", and the program goes
  on, since such lookups belong to the workloads;
- an access by an index outside the elements is refused and never gives another
  value;
- a handle to a removed object answers "not there", and the program goes on;
- a request for more room than can exist or was given is refused, and never
  leads to a smaller room than asked for without a report;
- after a refusal that lets the program go on, the content is as it was before.

For each operation the description of the workload says what it answers, whether
the program goes on or stops, and the state after a refusal. One list of tests,
the same for all languages, calls each pool, map and list only from outside and
compares the answers. The means are free: the checked function of a library
where it has two (`at()` in C++, for example), an option of the library, or a
check in front of the call.

**Different guarantees never share a table.** The main table of this class holds
only programs that give all guarantees required above. If one of them cannot be
reached, the program goes to a separate table for exactly the set of guarantees
that it does give. The page names what is missing there and compares no figure
across tables. This holds for Chidoli like for every other language.

What a program guarantees beyond the list, such as a limit to the depth of the
stack, no races between threads, or no use of a reference after its list has
grown, is marked in its row. Its cost is part of the figure and is not
separated.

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
- `-ffp-contract=off` for C and C++, because of rule 9. Chidoli passes this
  option to its C compiler itself;

- `-std=c17` and `-std=c++20`, and the same C and C++ libraries for Clang and
  GCC.

The programs of the first class get the same options plus their checks:
`-C overflow-checks=on` for Rust, `-Osafe` in place of `-Ofast` for Zig, and
`-D_GLIBCXX_ASSERTIONS` for C++, whose library is the one of GCC with both
compilers on Linux. On the Mac it is libc++ of Apple, with
`-D_LIBCPP_HARDENING_MODE=_LIBCPP_HARDENING_MODE_FAST`.

The complete commands, as they ran, are published, with the environment
variables and settings files that can change them. Cargo runs without settings
of the user.

Programs use the standard library of their language and no other package. What
is missing there is written by hand and counted as code of the program.

### 3. What a frame is

The clock is read before and after one frame, in the same process. Outside the
measured time lie: making the input and the first state, which the description
of the workload lists with the room that may be reserved, the last digest over
all objects, and all output. Inside lie the work of the frame, memory that the
frame itself asks for and gives back, and keeping the results of the frame. The
digest over these results is made after the last frame.

| Workload | One frame |
| --- | --- |
| `spawn` | of 160,000 objects a quarter is removed through handles and as many are created; then all are moved |
| `particles_columns` | one step of 1,000,000 particles |
| `maps` | with 100,000 keys: as many lookups, a quarter without a hit; a tenth of the values replaced; a tenth of the keys removed and put back; every value changed |
| `particles_lanes` | one step of 500,003 particles that bounce off two posts, written with SIMD types, or the compiler's own SIMD functions where its stable version has no types |
| `sprites` | 64,000 sprites move in a room with walls, are put into a list and drawn |
| `orders` | 1,000 messages, about one in five of them wrong |

[One page per workload](workloads/README.md) describes the frame without naming
a language: order of the steps, types, random numbers, what counts toward the
checksum, and the expected checksum. Every result that a frame computes counts,
such as each lookup without a hit and each refused message.

`sprites` draws through a function written in C, the same object file for all
languages. It is called once per frame. Preparing its input counts as part of
the frame. Its share is measured in a separate run of each program and stated.

In `orders` all programs get the same messages, which keep the number of open
orders near the stated size. What makes a message wrong, an amount that does not
fit in 64 bits included, is part of the task and is found in both classes. A
wrong message must leave the state exactly as it was; some fail at once, some
only after the first changes. **How** a program does that is its own choice:
check first, undo by hand, or, in Chidoli, an attempt, which today copies the
book before each message. The cost of that copy grows with the book. So the
workload has two sizes, 64 and 4,096 open orders, and both are shown. The way
that a program uses stands beside its figure.

**A test of its own shows that nothing changed.** It is not part of the
measurement: its comparisons are not in the measured program and its time is not
reported. It builds the same source of the book and of the handling of messages,
with the options of each class, and

- writes down the complete state before each wrong message and compares it
  afterwards, field by field. The state is everything that a later message or a
  reader can observe: every field of every order, the order in which they are
  listed, what each number finds in the map, the sums and
  counters, how many more orders fit, and what each handle finds, those to
  removed orders too;
- then goes on from both states with the same further messages, which add,
  remove and use places again until the book is full. All answers must be the
  same, and the handles given out too. So a difference that shows only later is
  found as well. Addresses in memory do not count;
- does so for every kind of wrong message, at every point where it can fail,
  with an empty, a half full and a full book, at both sizes, and with 100,000
  messages made from published seeds. A table shows what was covered; a
  combination that cannot occur is named with the reason;
- plays each list of messages also without the wrong ones: the answers to all
  right messages and the final state must be the same;
- compares every answer and every state with those of a simple program written
  only for this test, which copies everything and makes no use of the measured
  programs. Handles are compared with it by what they find, since each program
  numbers its places in its own way. This program is `reference/orders.c`; it
  takes any list of messages and gives the complete state after each one. The
  lists with every kind of wrong message come with it
  ([`orders`](workloads/orders.md)).

The test itself is tested in each program, with errors put in on purpose: a step
of the undoing left out, where there is one; a change written before the check;
a sum that is changed by a refused message. It must find each. A program that
does not pass is not measured.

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
  test values and with the form for maps that use other bits of it. How evenly
  it spreads the keys over the places, and how often the marks that a map keeps
  beside its keys are the same by chance, is counted for each map and published.
  A map qualifies if this is its own function or if it takes one from outside. A
  language whose map does neither (Odin), or that has none (C), gets a map
  written by hand after the one of Chidoli, and the row says so. The page also
  says that the function was chosen because Chidoli's map takes no other.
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
- A fixed C file is built before the programs of each round as a control. If the
  slowest of its ten builds takes more than 1.10 times as long as the fastest,
  the attempt is unsteady, and the rule on which attempt counts holds here too.

### 6. How size and code are counted

- **Size:** the bytes of the executable file after `strip`, linked as the
  compiler does by itself. The dynamic libraries it needs (`ldd`, on the Mac
  `otool -L`) stand beside it with their names. Their bytes are not added, and
  the page says that this favors programs that use libraries of the system.
- **Amount of code:** the source as written, after the usual formatter, counted
  by a published script. A name, a keyword, a number, a string and an operator
  count as one each. Comments, brackets, commas, semicolons and line ends do
  not, since languages differ in them by habit. Strings written in pieces and
  joined to one in the source count as one string, without what joins them,
  since that is a matter of layout. The script has a test for each language.
- Each token belongs to exactly one of four groups, the first that fits: parts
  shared by all (clock, output, the drawing function), only if they are the same
  for every language; checks written by hand; pools and maps written by hand;
  the task itself. What a language needs to use a shared part counts as the
  task. All four numbers and the sum of the last three are given. The page says
  what a language brings along instead.

### 7. Which instructions may be used

`x86-64-v3`, with the wide SIMD instructions (AVX2) that most x86-64 processors
of the last ten years have, for every language and in both classes. All the
compilers can be told so. `chidoli build` has no option for it; it calls the C
compiler named in `CC`, so `CC` names a script of two lines that adds
`-march=x86-64-v3`. That works with v0.4.0, and the page says so. On the Mac,
every compiler is told `apple-m1`, the first of these processors.

Before the programs are reviewed (rule 8), a small program per compiler and machine shows
which instructions the compiler really used, and the result is published with
the exact option. A compiler that cannot be told so gets a row that says so.
Libraries that come ready built keep the target they were built for; the page
names them.

### 8. Who looks at the programs before the measurement

The programs of all languages were written with the help of one AI. The first
measurement does not wait for proposals from outside: few people know this
repository, so a period in which nobody answers would only look like a check.
Each program is reviewed instead, before those who work on the comparison see
any figure of it.

**The reviewer** is an AI of another maker than the one that helped to write the
programs. **The question** is the same for every language and workload: would an
experienced user of this language write the program so, and is there a usual way
that is faster and keeps the rules of this page? The reviewer gets the
description of the workload, this page, the program with its options, and links
to the official documentation of the language, Chidoli's too.

**The same conditions:** before the first review, one model with its version and
settings, the text of the question, the tools it may use and the rule for
choosing the documentation are published. They hold for every language in both
rounds. A review covers all that the language has for the workload: both maps,
both sizes of the book, both classes, and the variants for each compiler and
processor. The published answer begins with the list of files and options that it
covers.

**The steps** are the same for all languages at the same time:

1. The reviews begin when all programs of all languages, the descriptions, the
   scripts, the options, the limits and the versions of the compilers, Chidoli's
   too, are published in one commit and pass the checks of this repository.
2. The first round: one review for each language of each workload, all of this
   commit. No program changes before the round is complete.
3. The accepted proposals are carried out, also those of people that arrived by
   then. One that would help other languages is carried out there too. All
   decisions are published with the new commit.
4. The second round: one review for each language of each workload, all of the
   new commit. Now only errors that would make a result wrong are repaired, in
   every program that has them, and the repair is published and tested. Other
   proposals are listed on the page of the results and wait for the next
   measurement.
5. Everything is frozen under one tag and measured together. An error found
   later that makes a result wrong is repaired under a new tag, with its reason,
   and all programs are measured again.

From step 1 on, the descriptions, the options, the limits, the versions and the
measuring scripts stay as they are. If one of them has to change, the reason is
published and step 1 begins again for all languages.

**No figures before the freeze.** Until step 5 nobody who works on the
comparison collects or looks at a performance figure of one of these programs,
of a variant or of a part of its workload, profiles included. The reviewer does
not either. If it happens by accident, the page of the results says so. A
proposal is accepted because it is the usual way or repairs an error, never
because of a figure. The tests run the programs with their clock, but only check
that the times are numbers that fit the length of the run, and delete them. The
limits and the test of the machine come from the control program and other
programs made for it; none of them holds the task of a workload. The programs of
rule 7 show instructions, not times.

**What is published:** for each review the maker, the name and the version of
the model, its settings, the commit, all that it was given and its whole answer;
and for each proposal whether it was accepted and why. Each review is a session
of its own. A request is repeated only if it failed without an answer, and every
attempt is listed. An answer without a proposal is an answer.

**What such a review does not show.** The page of the results says beside them:
no review by an independent human expert was arranged; the reviews were made by
an AI, which knows some languages better than others; they do not show that every
program is equally well written or as fast as it could be. What people from
outside contributed is listed separately.

**Proposals are welcome at any time**, and each gets an answer. One that arrives
after step 3 counts from the next measurement, in which all programs are
measured again. The page of the results asks for them.

### 9. Floating-point numbers

The same rules hold for all languages, in both classes, for programs and for the
C made from Chidoli.

- **Format and precision:** `f32` is IEEE 754 binary32 and `f64` is binary64.
  Each operation is computed in the type that the description of the workload
  names and rounded to it at once. No operation is done in a wider type unless
  the description says so, and each conversion between the types is named there.
- **Rounding:** to the nearest value, ties to even. No program changes the
  rounding mode or turns very small numbers (subnormal ones) into zero.
- **No fused operations:** a multiplication and an addition are two operations
  with two roundings. Neither a compiler nor a program joins them (FMA),
  although the processors could.
- **Order:** the description gives the order of the operations with parentheses.
  Compilers may not rearrange them or compute them less exactly: no
  `-ffast-math`, no single option that allows joining, rearranging, approximate
  division, another sign of zero or subnormal numbers turned into zero, and no
  mode of this kind in another language. Options that only concern unused error
  reports, such as `-fno-math-errno`, are allowed. A compiler may use SIMD
  instructions or leave a step out only if every bit of the result stays the
  same.
- **Sums** over many elements are taken from the first to the last, in one
  variable. If a workload is to add in several lanes, the description fixes
  their number and how they are joined at the end, and every language does the
  same.
- **Functions:** `+`, `-`, `*`, `/`, square root and comparisons, which IEEE 754
  defines to the last bit. Other functions, such as a sine, may differ between
  libraries and are not used.
- Workloads produce no NaN, whose bits may differ.

Three checks show that the rules are kept. A program that fails one is not
measured.

- **Bit by bit:** in the correctness run without a clock, every floating-point
  result that the description names is compared with that of a separate, simple
  reference program, as the raw 32 or 64 bits, the sign of zero included.
- **Cases that tell the difference:** the functions of the program run on
  published inputs whose result changes if operations are joined or rearranged,
  computed in a wider type, rounded in another way, or if subnormal numbers
  become zero. The rounding mode is read at the start and the end.
- **Machine code:** a script searches all code of the program that the frames
  can reach, helpers included, for fused instructions. In the trial on Linux no
  executable contained one.

These rules cost speed that a program could gain otherwise, for all languages
alike. The page says so.
