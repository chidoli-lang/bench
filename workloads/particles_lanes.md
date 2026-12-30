# `particles_lanes`: SIMD

**State.** 500,003 particles with `x`, `y`, `vx`, `vy` (`f32`), and two posts
with `x`, `y`, `r` (`f32`): (4, 2, 3) and (12, 6, 4). The number of particles is
odd on purpose, so that some are left over beside every width.

**Room:** 500,003 particles.

**First state.** `rng = 246813579 + bias` (`i64`). `draw(m)` makes the step
`rng = (rng * 1103515245 + 12345) % 2147483647` and gives
`f32(rng % m) * 0.0009765625`, which is exact. For `i` from 0 to 500,002, in
this order:

- `x = draw(16384)`, `y = draw(8192)`
- `vx = draw(4096) + 0.25`, `vy = draw(1024) + 0.25`

No two particles are the same.

**Each frame**, for every particle:

1. `x = x + (vx * 0.016)`, `y = y + (vy * 0.016)`.
2. For each post, with `dx = x - post.x` and `dy = y - post.y`: the particle
   touches it if `(dx * dx) + (dy * dy) < post.r * post.r`.
3. If it touches at least one post, `vx = -vx` and `vy = -vy`, once.

The particles do not depend on each other, so any number of them can be done at
once with the same result. This workload shows how a language lets a programmer
write that: the programs use SIMD types or functions, with the width that the
programmer chooses. How the data lie in memory is free.

**Results of a frame:** none.

**Last state:** for each particle in order `x`, `y`, `vx`, `vy`.

**Build after a change:** both numbers 0.016 become 0.017, 0.018, 0.019 and so
on. They may stand in the program as one constant.
