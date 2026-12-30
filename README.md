# bench

This repository will compare [Chidoli](https://github.com/chidoli-lang/chidoli)
with C, C++, Rust, Odin and Zig: speed, memory, compile time and size of the
same programs. The aim is to find where Chidoli is strong and where it is weak.
There is no total score and no ranking.

**No result is published yet.** The rules come first, so that everyone can read
them before anything is published: [METHOD.md](METHOD.md). Open an issue if one
of them is unfair to a language. What the programs do is described in
[workloads/](workloads/README.md), with a simple reference program for each in
`reference/`. The programs to be measured are being written, in
[programs/](programs/README.md); all six workloads are there, and some tests are
still missing.
