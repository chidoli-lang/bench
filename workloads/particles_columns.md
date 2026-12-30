# `particles_columns`: a few fields of many objects

**State.** 1,000,000 particles with `px`, `py`, `vx`, `vy`, `mass` (`f32`),
`kind` (`u8`) and `tag` (`i64`). A frame uses only four of the seven, so it
matters how they lie in memory; that is free, but each particle has all seven.

**Room:** 1,000,000 particles.

**First state.** For `i` from 0 to 999,999:

- `px = f32(i + bias) * 0.25`, `py = f32(i + bias) * 0.125`
- `vx = (f32(i % 1024 + bias) * 0.5) + 0.1`,
  `vy = (f32(i % 512 + bias) * 0.25) + 1.0`
- `mass = 1`, `kind = i % 4`, `tag = i`

**Each frame**, for every particle: `px = px + (vx * 0.016)`,
`py = py + (vy * 0.016)`.

The two products are computed in every frame. A list of `vx * 0.016` made before
is not allowed, nor is leaving out `mass`, `kind` or `tag` because they can be
computed from `i`.

**Results of a frame:** none.

**Last state:** for each particle in order `px`, `py`, `vx`, `vy`, `mass`,
`kind`, `tag`.

**Build after a change:** both numbers 0.016 become 0.017, 0.018, 0.019 and so
on. They may stand in the program as one constant.
