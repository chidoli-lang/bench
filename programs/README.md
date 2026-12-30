# The programs

One directory per workload, with one main file per language. So far there are
[`particles_columns`](particles_columns) and [`spawn`](spawn). **Nothing has been
measured with them**, and the 28 days for proposals have not begun; comments are
welcome now.

    programs/build.sh WORKLOAD      builds its programs, with Chidoli v0.4.0
    programs/test.sh WORKLOAD       tests them, without measuring

`build.sh` names the compilers that it needs. In `out/programs/<workload>/` it
writes every command as it ran to `commands.txt`, with the calls of the C compiler
that Chidoli makes, and the versions and the
variables that can change a build to `versions.txt`. Both scripts run for every pull request
and every push to `main`, on Linux and on a Mac.

## How they are written

- **One source for both classes.** The class "same checks" is chosen by options
  only. A check that a language or its library has is used from there. The others
  are in one place per language: [`common/checks.h`](common/checks.h) for C and
  C++, `add` and `mul` in [`common/run/run.odin`](common/run/run.odin) for Odin. In the
  practical class these are the plain operations.
- **The way of the language.** In `particles_columns` the data by columns are a struct of arrays in C, of
  `std::vector` in C++ and of `Vec` in Rust, `std.MultiArrayList` in Zig, `#soa`
  in Odin and `soa` in Chidoli. The fields are the seven of the page. The form of
  each loop was chosen before any time was seen. The pools of `spawn` are below.
- **Clock and output are the same C functions for all**
  ([`common/run.h`](common/run.h)), in object files of their own, compiled by
  Clang. `bench_start` reads the clock at its end and `bench_stop` at its
  beginning. The time is computed there, so no program does it.

## How they are tested

A program is linked with one of two files. With `run_measure.c` it prints the time
of each frame and the checksum. With `run_check.c` the reference program runs
beside it, and all bits of every result and of every value of the state are compared
after each of the 1,050 frames. The source and the options are the same, so the tested program
is the measured one. `test.sh` also tests that

- the times are numbers from 0 on, not all 0, and together at most about a second
  longer than the run, which finds a wrong unit but not a small error;
- the result depends on `bias`: with two other values it is that of the reference
  program with them;
- numbers are rounded to nearest and very small ones are kept, when the program
  asks for `bias`, before and after each frame, and at the end;
- the whole executable, also what no frame reaches, contains no instruction that
  joins a multiplication and an addition. Dynamic libraries are not read; no frame
  calls one in its source;
- with the largest `bias` that the workload allows each program runs to the end, and
  with one more those of the class "same checks" stop with a message about an
  overflow. In `particles_columns` it is `i + bias` of the last `i` that no longer
  fits, in `spawn` the first step of `rng`.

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
| More objects than there is room | stops | refused; the program stops | stops |

The pools by hand have the simpler of the two forms, that of the library of Odin. A
removal touches fewer places in memory there than in the pool of Chidoli. With
many empty places going through all would cost more, but in this workload there are
none after the creations. So the form was not chosen for the sake of Chidoli.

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

**Not done yet:** the test that no handle finds a removed object, also after its
place was given away, and that a full pool refuses: one list of steps for all
pools, as METHOD.md asks for. The checksum says nothing about it. Also a test for each kind of access to an element with an index
outside, as rule 1 of [METHOD.md](../METHOD.md) asks for, the inputs of rule 9
that show joined or rearranged operations one by one, and the program that shows
which instructions each compiler uses. They come before the programs are opened.
