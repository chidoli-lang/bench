# The measurement

What METHOD.md needs beside the programs of the workloads. The script that runs a whole
measurement is not written yet, and nothing here has been used to measure a program.

- `control.c` is the control: a fixed C program that runs before the programs of each round. It is
  no entry. Each of its frames goes eight times through 1 MiB, and every step needs the result of the
  one before it. One executable is used for a whole attempt. It uses the same clock and output as
  the programs.
- `sampler.c` is the second program of the section "The machine". It reads the files that it is
  given, such as `cpuinfo_avg_freq` of the measured core and `temp1_input` of `k10temp`, about every
  10 ms. Each line has the time before the first file was read and after the last one, from the clock
  that the frames use, and the numbers. What was not one whole number of at most
  18 digits and the end of its line is `-`: not recorded. It reads
  once before it says that it is ready and once more after it was asked to end, and prints only then.
  It also ends when the script that uses it is gone.
- `samples.awk` sets the samples beside the frames. A sample counts as in the measured frames if it
  has a value and the time of its reading overlaps at least one of them.
- `test.sh` tests all of them. It also puts eleven errors into the sampler on purpose, such as
  another clock, a 0 in place of a missing value or an old value, and each must be found.

So that a sample can be set beside a frame, every program prints for each frame when it began
as well as how long it took.
