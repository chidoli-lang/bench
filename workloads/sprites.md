# `sprites`: a piece of game code

**State.** 64,000 sprites with `x`, `y`, `vx`, `vy`, `timer` (`i32`) and `color`
(`u32`); a room of 20 by 12 tiles; a screen of 160 by 96 pixels, which the
shared functions in [`shared/sprites_draw.h`](../shared/sprites_draw.h) hold. A
tile has 8 by 8 pixels.

**Room:** 64,000 sprites. The list of rectangles belongs to a frame; it may be
kept or asked for anew.

**The room**, row by row from the top, `#` a wall, `.` floor and `N` a nest:

    ####################
    #..................#
    #.N..............N.#
    #..................#
    #....####..####....#
    #....#........#....#
    #....#........#....#
    #....####..####....#
    #..................#
    #.N..............N.#
    #..................#
    ####################

The program reads this text once, before the first frame, and keeps each tile as
one of three kinds.

**First state.** `rng = u32(2463534242 + bias)`. A step of `rng` is
`rng = rng xor (rng << 13)`, `rng = rng xor (rng >> 17)`,
`rng = rng xor (rng << 5)`, where bits shifted out are lost. For `i` from 0 to
63,999:

- after a step, `x = 16 + rng % 128`; after another one, `y = 16 + rng % 64`
- `vx` is -1 if `(i + bias) % 2` is 0, otherwise 1; `vy` is -1 if
  `(i + bias) % 3` is 0, otherwise 1
- `timer = (i + bias) % 16`
- `color = 0x204060 + ((i * 2654435761) and 0x00FFFFFF)`, computed as `i64`

The screen is opened once and never cleared.

**Each frame:**

1. For every sprite, where a place `(x, y)` is a wall if `x` or `y` is negative,
   if its tile (`x / 8`, `y / 8`) lies outside the room, or if that tile is a
   wall:
   - if `(x + vx, y)` is a wall, `vx = -vx`, otherwise `x = x + vx`;
   - then, with the new `x`, if `(x, y + vy)` is a wall, `vy = -vy`, otherwise
     `y = y + vy`;
   - if `timer > 0`, `timer = timer - 1`, otherwise `timer = 15` and
     `color = color xor 0x00102030`.
2. A list gets one rectangle per sprite, in the order of the sprites, with `x`,
   `y`, `width = 1`, `height = 1` and `color`.
3. `sprites_draw` is called once with the screen and the whole list.

Some sprites begin inside a wall and only turn around there. That is wanted.

**Results of a frame:** the `u64` that `sprites_draw` returns, a sum over all
rectangles. It is part of the checksum, so that a frame that is not
drawn changes the checksum of a measured run too, although later frames hide
it on the screen. The correctness run also compares the screen after every
frame.

**The list itself** is compared too, since two lists in a different order can
give the same screen and the same sum. The correctness run stands between the
program and `sprites_draw`: it compares every field of every rectangle in order,
for all 1,050 frames, and refuses a frame with no call or with two, and a call
outside a frame. The object file for the measurement has no such code.

A program that stands alone can be compared as well: linked with
`shared/sprites_draw.c` built with `-DSPRITES_RECORD`, it writes each list to the
file that the variable `SPRITES_RECORD` names, and `reference/compare_rects.sh
PROGRAM` names the first difference.

**Last state:** for each sprite in order `x`, `y`, `vx`, `vy`, `timer`, `color`,
then `sprites_hash` of the screen.

**Build after a change:** the 15 in step 1 becomes 16, 17, 18 and so on.
