# Inputs that show how a program computes

Rule 9 of [METHOD.md](../METHOD.md) fixes each operation with floating-point
numbers. With most inputs a program that breaks the rule still gives the same
bits. For each input in [floats.txt](floats.txt) one other way to compute gives
another result. [`reference/floats.c`](../reference/floats.c) looks for them,
always in the same order, computes both ways and stops if they agree.

All numbers are written as their bits, in hexadecimal digits.

**`particle NAME x y vx vy x' y' hit`** is one particle before and after a frame
of `particles_columns`, `particles_lanes` or `spawn`: `x' = x + (vx * 0.016)`, and
the same for `y`. `hit` is 1 if it then touches a post of `particles_lanes`, so
that there `vx` and `vy` change their sign. With `vx = +0` the result `-0` shows
that it touched. One particle more makes their number odd, so that each comes to
every place of a SIMD vector.

| Name | What would give another result |
| --- | --- |
| `move_joined` | the multiplication and the addition joined, with one rounding |
| `move_wide` | both computed as `f64` |
| `move_wide_constant` | 0.016 taken as an `f64` |
| `move_divided` | `v / 62.5` in place of `v * 0.016` |
| `move_up`, `move_down`, `move_to_zero` | another rounding mode |
| `move_small_...` | a very small (subnormal) number that is read or made becomes 0 |
| `move_no_step` | the addition left out for `v = 0`: `-0 + 0` is `+0` |
| `move_minus_zero` | the sign of a zero lost: `-0 + -0` is `-0` |
| `touch_joined_...` | `dx * dx` or `dy * dy` joined with the addition |
| `touch_wide` | everything computed as `f64` |
| `touch_wide_squares` | only the squares and their sum computed as `f64` |
| `touch_second_moved`, `touch_first_moved` | `dx * dx < r * r - dy * dy`, or the same with `dy` first |
| `touch_opened` | `x * x - 2 * x * px + px * px` in place of `(x - px) * (x - px)` |
| `touch_or_equal` | `<=` in place of `<` |
| `touch_up`, `touch_down`, `touch_to_zero` | another rounding mode |

There is one input for each sign or each post, and for a post one for each
answer, as far as the search finds one.

**`sum NAME result x y x y ...`** is `removed_pos` of a frame of `spawn`: the sum
of `f64(x + y)` over 40,000 objects in the order in which they are removed. The 13
pairs repeat.

| Name | What would give another result |
| --- | --- |
| `sum_mixed_1`, `sum_mixed_2` | the sum taken backward, in 2, 4 or 8 lanes or in two halves; `x + y` computed as `f64`; `x` and `y` added one after the other; the sum kept as an `f32`; another rounding mode |
| `sum_small` | an `x + y` that is very small becomes 0 |
| `sum_minus_zero` | the first value taken as it is, not added to 0 |

What the first state computes from whole numbers is not here, since its inputs
are fixed. The comparison of every value with the reference program covers it.
