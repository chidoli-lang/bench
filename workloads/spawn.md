# `spawn`: creating and removing objects

**State.** 160,000 objects with `x`, `y`, `vx`, `vy` (`f32`) and `hp` (`i64`),
in a pool: a container that gives a handle for each object and finds the object
by it. `handles[i]` is the handle of object `i`. `order` is a list of the
numbers 0 to 159,999 and `turn` one of the numbers 0 to 39,999.

**Room:** 160,000 objects and handles.

**First state.** For `i` from 0 to 159,999, with
`f = f32((i * 13) % 1000 + 1 + bias) * 0.04`:

- `x = f`, `y = f * 0.5`
- `vx = f32(i64(i % 9) - 4 + bias) * 0.1`,
  `vy = f32(i64(i % 7) - 3 + bias) * 0.1`
- `hp = i % 50 + 10 + bias`

`order[i] = i`, then shuffled: `rng = 987654321 + bias` (`i64`); for `s` from
159,999 down to 1, `rng = (rng * 1103515245 + 12345) % 2147483647`, and
`order[s]` and `order[rng % (s + 1)]` change places. After it `turn[k] = k` is
shuffled in the same way with the same `rng`, for `s` from 39,999 down to 1.

**Frame `n`**, with `offset = n * 40000 % 160000`:

1. Remove. `removed_hp = 0` (`i64`), `removed_pos = 0` (`f64`). For `k` from 0
   to 39,999: the object of `handles[order[(offset + k) % 160000]]` is removed
   from the pool through its handle, and with its values
   `removed_hp = removed_hp + hp` and `removed_pos = removed_pos + f64(x + y)`,
   where `x + y` is an `f32`.
2. Create. `base = removed_hp % 100 + 10`. For `k` from 0 to 39,999, with
   `i = order[(offset + turn[k]) % 160000]` and
   `f = f32((i + n) % 1000) * 0.05`: a new object with `x = f`, `y = f * 0.5`,
   `vx = 0.25`, `vy = -0.125`, `hp = base + k % 17`. Its handle becomes
   `handles[i]`.
3. Move every object: `x = x + (vx * 0.016)`, `y = y + (vy * 0.016)`,
   `hp = hp + 1`.

All removals come before the first creation. `turn` gives the new objects an
order that has nothing to do with the one of the removals, so that no pool gets
each object back into its old place by its way of giving out places. The sums
are taken in the order of `k`.

**Results of a frame:** `removed_hp`, `removed_pos`.

**Last state:** for `i` from 0 to 159,999 the object that `handles[i]` finds:
`x`, `y`, `vx`, `vy`, `hp`.

**What the pool answers.**

| Call | If it can be done | Otherwise |
| --- | --- | --- |
| create | the handle | the pool is full: the program stops and says so, whether the pool itself stops or first reports it to the program |
| find by a handle | the object | "not there"; the program goes on, and nothing has changed |
| remove by a handle | the object, or its values | "not there"; the program goes on, and nothing has changed |

A handle is one that this pool gave out. No program makes one from numbers.

**Handles to removed objects.** No frame uses one, so the checksum says nothing
about them. In the class "same checks" the tests of rule 1 do: they keep the
handles that a frame removed and look them up after the new objects were made,
and none may find anything.

**Build after a change:** the 17 in step 2 becomes 18, 19, 20 and so on.
