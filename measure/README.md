# The measurement

What METHOD.md needs beside the programs of the workloads. Nothing here has been used to measure a program yet.
The builds of rule 5 and the counts of rule 6 have no scripts yet, nor has the Mac.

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
- `test.sh` tests these three. It also puts eleven errors into the sampler on purpose, such as
  another clock, a 0 in place of a missing value or an old value, and each must be found.

## A whole measurement

`measure.sh` runs it on Linux, from the check of the source to the verdict; its head lists the steps.
Every limit of METHOD.md is once in `limits.txt`.

| Script | Does |
| --- | --- |
| `machine.sh` | checks mains power, profile, cores, automatic updates and load |
| `interference.sh` | the test of the machine: the control with and without the sampler |
| `order.awk` | the random order of each round, from the seed, the same with every awk |
| `attempt.sh` | one attempt, with `run.sh` for each run and `start.c`, which binds the program to its core and reads its memory |
| `figures.sh`, `evaluate.sh` | the figures of the runs and programs, which programs are told apart, and whether the attempt was steady |
| `test_scripts.sh` | tests all of these with made data whose figures are known, and with the control in place of the programs |

What METHOD.md leaves open is done so:

- The sampler runs beside every run of an attempt, that of the control too.
- A program gets an empty environment and the name `program`, so that neither depends on it.
- The limit on the clock rate holds for the control as for every program.
- Attempt n has the seed of the measurement plus n.
- A run that is not valid, such as one with another checksum, or a change of the machine breaks the
  attempt off. The measurement then ends too, since the reason must be looked at before anything
  goes on. What was begun stays and is published.

`REHEARSAL=1` runs every program once and keeps no time of it, to see that a measurement would run
through.

So that a sample can be set beside a frame, every program prints for each frame when it began
as well as how long it took.
