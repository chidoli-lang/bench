# The measurement

What METHOD.md needs beside the programs of the workloads. Nothing here has been used to measure a program yet.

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

`measure.sh` runs it, from the check of the source to the verdict; its head lists the steps.
The limits of METHOD.md that decide whether something is steady, accepted or told apart are in
`limits.txt`, and the programs that must be measured in `programs.txt`; `programs.sh` leaves out those of GCC on the Mac.

| Script | Does |
| --- | --- |
| `machine.sh` | checks mains power, profile, cores, automatic updates and load; the Mac has a list of its own (below) |
| `interference.sh`, `interference.awk` | the test of the machine: the control with and without the sampler |
| `list.sh` | copies the programs, so that no later build changes them |
| `order.awk` | the random order of each round, from the seed, the same with every awk |
| `attempt.sh` | one attempt, with `run.sh` for each run and `start.c`, which binds the program to its core and reads its memory, or `start_mac.c` |
| `warm_up.sh` | the warm-up before the test of the machine and before each attempt |
| `valid.sh` | whether a run is valid |
| `clock.sh`, `clock.c`, `clock.awk` | the cost of reading the clock |
| `drawing.sh`, `drawing.awk` | the share of the drawing function in `sprites` |
| `figures.sh`, `evaluate.sh`, `evaluate.awk` | the figures of the runs and programs, which programs are told apart, and whether the attempt was steady |
| `control_runs.sh`, `control_runs.awk` | what the limits are settled with: attempts in which every program is the control, so that all differences are those of the machine. No program of a workload runs |
| `sensors.sh` | where the system reports the clock rate and the temperature |
| `test_scripts.sh` | tests these with made data whose figures are known, and with the control in place of the programs, on Linux and on the Mac; `list.sh` and `measure.sh` run only in a rehearsal |

What METHOD.md leaves open is done so:

- The sampler runs beside every run of an attempt, that of the control too, and beside those for the clock and
  the drawing function. What it says about these two is published and has no limit.
- A warm-up ends with the first run of the control that ends after the time in `limits.txt`. Its runs are
  checked like all others, so a run that is not valid ends the test of the machine or the attempt.
- A program starts 0.3 seconds after the sampler; without a sampler the script waits as long. A
  sampler that is not ready then is begun again.
- What the system counts for each processor is written down before and after each run, so that
  other load can be seen. There is no limit for it.
- Before every run and after the last one of an attempt and of the test of the machine, the machine is
  checked, without the load.
- The cost of reading the clock is the time of a frame with nothing in it, with the object file of the clock that the programs have. It is
  reported and never subtracted.
- The share of the drawing function comes from one more run of each program of `sprites`, after the steady
  attempt, with the sampler beside it, in a random order of their own. It is the median over the measured frames of the time of the call,
  divided by that of its frame, with the lowest and highest. The program is linked with
  `programs/common/run_draw.c`, which reads the clock twice more in each frame; the
  drawing function is the same source with the same options under another name. If this run fails, the
  measurement ends with an error, but the steady attempt stays valid.
- A run without any clock rate counts as not recorded, since this machine reports it.
- The program of Chidoli for `maps` stands in the tables of `maps_same_hash` too, with the same runs.
- A program gets an empty environment and the name `program`, so that neither depends on it.
- The limit on the clock rate holds for the control as for every program.
- Attempt n has the seed of the measurement plus n.
- A run that is not valid, such as one with another checksum, or a change of the machine breaks the
  attempt off. The measurement then ends too, since the reason must be looked at before anything
  goes on. What was begun stays and is published.

`REHEARSAL=1` runs every program once and writes nothing that tells its time or memory, to see that a measurement would run
through.

### On the Mac

The Mac gives less than Linux without administrator rights, so some things differ. METHOD.md has the rules:

- Nobody can bind a program to a core. The system chooses, and it can move a program to one of the slower cores. `start_mac.c` writes
  down how long each run was on the fast cores and how many cycles it took there, by what the system counts for the
  program. `cores.txt` has the share in percent, rounded down, and the mean clock rate of each run. A share below the one in `limits.txt`, or one that is not known, makes
  the attempt unsteady.
- The clock rate and the temperature are not recorded during a run, so the two rules about the clock rate do not hold.
- The sampler reads the thermal warning of the whole system, the one of `pmset -g therm`. One above 0 in the measured frames makes
  the attempt unsteady. A warning that the system never gave is "not recorded". The system also says when the warning changed, so one that
  came and went between two samples is found too. As a sample speaks for the time since the last one, the first after the frames counts too.
- The sampler also reads the thermal pressure, from 0, nominal, to 4, in the same way. One above 0 or one that is not recorded makes the attempt unsteady,
  and the highest of each program is published.
- The frames use `CLOCK_MONOTONIC_RAW`, since `CLOCK_MONOTONIC` counts whole microseconds there.
- Before a measurement `machine.sh` asks for mains power, no mode that saves power, no backup, no thermal warning
  or pressure, and no other load. The first three must stay so during an attempt. Whether automatic updates are stopped is not
  checked: what they do counts as load.
- `caffeinate` keeps the Mac awake until the script ends.
- If `start` is killed at once, its program goes on to its end, and a process that a program puts into another group is not found.
  No program here does that.

## Builds and sizes

`compile.sh` measures the time to compile, and its head lists the steps. `change.sh` makes
the change for the second build, in the file that `source.sh` names; `built.sh` runs the executables
afterwards and compares their checksums, with `workloads/after_change.txt` after a change, which
`reference/after_change.sh` makes with the reference programs. `builds.awk` makes the figures.
`test_builds.sh` tests these parts with made data.

What rule 5 leaves open is done so:

- The command is the one of `programs/build.sh`, word for word. The object files that all programs
  share are there already. So the time holds the program and what it brings from its own library.
- The empty program of a language is built with the same command, only with another source.
- To empty all caches means a new `HOME`, no other variable but `PATH`, `TMPDIR` and those that name
  the compilers (`clean.sh`), and no `zig-cache`. A compiler behind `ccache` or the like is refused if its
  file has such a name. The programs whose speed and size are measured are built with the same
  environment. The files of the system are not removed from memory; the round before the ten
  reads them.
- The change is made in the file where the number stands. For some programs of `maps` and for
  Chidoli's `orders` that is not the main file but one that it includes or imports.
- The control is `reference/orders.c`, compiled with `-O3`.
- The machine is checked before each program, as before a run. The clock rate is not watched, since
  rule 5 names no limit for it.

`sizes.sh` strips the executables of a measurement and names the dynamic libraries they need (rule 6).

## The amount of code

`code.sh` prints the four numbers of rule 6 and the sum of the last three for each workload and language.
`code_files.sh` finds the files of a program and `code.awk` counts. `test_code.sh` has a case for each language,
compares the files of C and C++ with those that the compiler reads, and sees that a formatter changes no
number. With `-v show=1`, `code.awk` prints every token with its group, so anyone can check one.

What rule 6 leaves open is done so:

- The group is named in the source, by a comment `Counted as: checks`, `pools and maps` or `task`, which
  holds until the next one. What no comment names is the task. `nothing` is for code of tests that is in no
  measured program.
- Shared by all are only the C files that are linked to every program of a workload. The declarations with which a language uses
  them are the task.
- Checks are the functions in `common/checks.h` and `common/run/run.odin`, in both forms, with and without the check. Where C and C++
  write `at(i, n)`, all but `i` is the check. A call such as `add(a, b)` counts where it stands, like the
  `+` that it replaces, with one name. Where the page about
  [guarantees](../programs/guarantees.md) says that too much room is refused by hand, that comparison and
  its message are a check too, and so is the one for a full pool or map.
- Pools and maps are `spawn/pool.*`, `orders/table.h` and, in `maps_same_hash`, the tables and the hash
  function. What an object of them holds is the task. To compare the place and the version of a handle is
  how a pool finds an object, so both belong to the pool.
- The code for SIMD instructions in `particles_lanes` is the task, for the processor that is measured. So is the clipping of a
  rectangle in `sprites`.
- Of `particles_lanes/lanes.h`, which C and C++ share, and of a file in `common/` or `shared/` that serves several workloads, a function counts only if the program calls it, directly or
  through another. The rest of such a file counts.
- A colon alone counts as little as a comma. `.`, `->`, `=>`, `::` and `..` are operators.
- Angle brackets around types are brackets. So are `#[`, `@(`, and the bars around the names of a block, as in
  `|x|`. This is told by the spaces that the formatters put around operators.
- A name keeps its sign: `assert!`, `@as`, `#soa`, `$T` and `'a` are one name each.
- Strings are joined to one side by side, with `+`, `++` or `concat!`. This matters most for the room of `sprites`,
  which has twelve pieces in five languages and one in Chidoli. If each piece and what joins them counted, C and C++ would
  have 11 tokens more there, Rust 12, and Zig and Odin 22.
- `#include` with its file is a name and a text.
- Numbers that the build gives to a program, such as the room of `orders`, do not count, also not the line that
  `programs/build.sh` writes for Zig. Chidoli has no such option, so its files for them count.
- One source stands for both classes and for every compiler of a language.

So that a sample can be set beside a frame, every program prints for each frame when it began
as well as how long it took.
