# The programs

One directory per workload, with one source file per language. So far there is
[`particles_columns`](particles_columns), as the first example of how the others
will be written. **Nothing has been measured with it**, and the 28 days for
proposals have not begun; comments are welcome now.

    programs/build.sh       builds all of them, with Chidoli v0.4.0
    programs/test.sh        tests them, without measuring

`build.sh` names the compilers that it needs and writes each command to
`out/programs/<workload>/commands.txt`. Both scripts run for every pull request
and every push to `main`, on Linux and on a Mac.

## How they are written

- **One source for both classes.** The class "same checks" is chosen by options
  only. A check that a language or its library has is used from there. The others
  are in one place per language: [`common/checks.h`](common/checks.h) for C and
  C++, `add` in [`common/run/run.odin`](common/run/run.odin) for Odin. In the
  practical class these are the plain operations.
- **The way of the language.** Data by columns are a struct of arrays in C, of
  `std::vector` in C++ and of `Vec` in Rust, `std.MultiArrayList` in Zig, `#soa`
  in Odin and `soa` in Chidoli. The fields are the seven of the page. The form of
  each loop was chosen before any time was seen.
- **Clock and output are the same C functions for all**
  ([`common/run.h`](common/run.h)), in object files of their own, compiled by
  Clang. The clock is called twice for each frame, and everything else outside the
  measured time.

## How they are tested

A program is linked with one of two files. With `run_measure.c` it prints the time
of each frame and the checksum. With `run_check.c` the reference program runs
beside it, and all bits of every value of the state are compared after each of the
1,050 frames. The source and the options are the same, so the tested program
is the measured one. `test.sh` also tests that

- the result depends on `bias`: with 5 it is that of the reference program with 5;
- numbers are rounded to nearest and very small ones are kept, at each frame;
- the executable contains no instruction that joins a multiplication and an
  addition;
- each program of the class "same checks" stops if `i + bias` overflows.

## Who makes the checks in `particles_columns`

| Language | Integer overflow | Bounds | Removed objects |
| --- | --- | --- | --- |
| Chidoli | language | language | none in this workload |
| C | by hand: `add` | by hand: `at` | |
| C++ | by hand: `add` | option: `-D_GLIBCXX_ASSERTIONS`, for `[]` | |
| Rust | option: `-C overflow-checks=on` | language | |
| Zig | option: `-Osafe` | option: `-Osafe` | |
| Odin | by hand: `run.add` | language | |

Only `bias` can make an operation overflow. The other operations on integers are
`i % 1024`, `i % 512` and `i % 4` with `i` from 0 on, and the counters of loops,
which stay below their limits; C, C++ and Odin have no check there. In the
practical class Chidoli keeps both checks, Rust and Odin keep the one for bounds,
and the others have none.

**Not done yet:** a test for each kind of access to an element with an index
outside, as rule 1 of [METHOD.md](../METHOD.md) asks for, the inputs of rule 9
that show joined or rearranged operations one by one, and the program that shows
which instructions each compiler uses. They come before the programs are opened.
