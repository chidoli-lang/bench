# The measurement

What METHOD.md needs beside the programs of the workloads. The script that runs a whole
measurement is not written yet, and nothing here has been used to measure a program.

- `control.c` is the control: a fixed C program that runs before the programs of each round. It is
  no entry. Each of its frames goes eight times through 1 MiB and computes with every number and the
  one before it, so its time depends on the clock rate and on the caches, and hardly on what a
  compiler makes of it. It uses the same clock and output as the programs.
- `sampler.c` is the second program of the section "The machine". It reads the files that it is
  given, such as `cpuinfo_avg_freq` of the measured core and `temp1_input` of `k10temp`, about every
  10 ms, and writes each number down with the time before and after the reading, from the clock that
  the frames use. What could not be read is `-`: not recorded. It prints only at its end.
- `test.sh` tests both and prints no times. It also puts errors into the sampler on purpose, such as
  another clock, a 0 in place of a missing value or an old value, and each must be found.

So that a sample can be set beside a frame, every program prints for each frame when it began
as well as how long it took.
