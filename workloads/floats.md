# Inputs that show how a program computes

Rule 9 of [METHOD.md](../METHOD.md) fixes each operation with floating-point
numbers. With most inputs a program that breaks the rule still gives the same
bits. For each input in [floats.txt](floats.txt), except those named `plain`, the
other way of the tables here gives another result. [`reference/floats.c`](../reference/floats.c) looks for them,
always in the same order, computes both ways and stops if they agree.

All numbers are written as their bits, in hexadecimal digits.

**`particle NAME x y vx vy x' y' hit`** is one particle before and after a frame
of `particles_columns`, `particles_lanes` or `spawn`: `x' = x + (vx * 0.016)`, and
the same for `y`. `hit` is 1 if it then touches a post of `particles_lanes`, so
that there `vx` and `vy` change their sign. With `vx = +0` the result `-0` shows
that it touched. The ones named `plain` show nothing: they give the list a length that
has no factor 2 or 3, so that in some run each input comes to every place of a
SIMD vector and to every particle that is left over behind the vectors.

| Name | What would give another result |
| --- | --- |
| `move_joined` | the multiplication and the addition joined, with one rounding |
| `move_wide` | both computed as `f64` |
| `move_wide_constant` | 0.016 taken as an `f64` |
| `move_divided` | `v / 62.5` in place of `v * 0.016` |
| `move_away_product`, `move_away_sum` | of two numbers that are as near, the one farther from 0, not the even one |
| `move_up`, `move_down`, `move_to_zero` | another rounding mode |
| `move_small_...` | a very small (subnormal) number that is read or made becomes 0 |
| `move_no_step` | the addition left out for `v = 0`: `-0 + 0` is `+0` |
| `move_minus_zero` | the sign of a zero lost: `-0 + -0` is `-0` |
| `touch_joined_...` | `dx * dx` or `dy * dy` joined with the addition |
| `touch_wide` | everything computed as `f64` |
| `touch_place_joined_...`, `touch_place_wide_...` | the new place stored as it should be, but for the comparison computed with joined operations or as `f64`; `..._x` or `..._y` says which |
| `touch_wide_x`, `touch_wide_y` | only one difference and its square computed as `f64` |
| `touch_away_x`, `touch_away_y` | a square in the middle of two numbers rounded to the one farther from 0 |
| `touch_wide_squares` | only the squares and their sum computed as `f64` |
| `touch_second_moved`, `touch_first_moved` | `dx * dx < r * r - dy * dy`, or the same with `dy` first |
| `touch_opened_x`, `touch_opened_y`, `touch_opened_both` | `x * x - 2 * x * px + px * px` in place of `(x - px) * (x - px)`, the same for `y`, or for both |
| `touch_early_x`, `touch_early_y` | `dx` computed as `(x - px) + (vx * 0.016)` and not from the new `x`, or the same for `dy` |
| `touch_or_equal` | `<=` in place of `<` |
| `touch_up`, `touch_down`, `touch_to_zero` | another rounding mode |

There is one input for each sign or each post, and for a post one for each
answer, as far as the search finds one. Near the second post `x - px` and `y - py`
are exact, so some ways can never give another answer there. **The tables are the ways that were
thought of, not all there are.** Beside these inputs stands the comparison of
every frame with the reference program.

**`sum NAME result x y x y ...`** is `removed_pos` of a frame of `spawn`: the sum
of `f64(x + y)` over 40,000 objects in the order in which they are removed. The 13
pairs repeat.

| Name | What would give another result |
| --- | --- |
| `sum_mixed_...` | each of these ways changes one of them: the sum taken backward, or backward within each part of 2, 4, 8 and so on up to 16,384 terms; in 2, 4 or 8 lanes or in two halves; `x + y` computed as `f64`; `x` and `y` added one after the other; the sum kept as an `f32`; another rounding mode, or `x + y` rounded away from 0 in the middle |
| `sum_small_x`, `sum_small_y`, `sum_small_result` | a very small `x`, `y` or `x + y` becomes 0 |
| `sum_minus_zero` | the first value taken as it is, not added to 0 |

The last line, `end`, gives the number of particles and of sums.

What the first state computes from whole numbers is not here, since its inputs
are fixed. The comparison with the reference program covers what a run shows of
it: every value after the first frame, and in `spawn`, where that frame removes a
quarter of the objects, the place of those only through their sum.
