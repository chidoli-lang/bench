# `maps`: a hash map

**State.** A map from `i32` to `i64` with 100,000 keys, and two lists of keys,
`lookup` and `live`, with 100,000 each. The programs hold keys, not the numbers
they are made from.

**Room:** the map is asked for 100,000 keys before the first one, and may grow
by itself later.

**Keys.** `key(i)`, with `x = u32(i)`: `x = x *w 0x9E3779B1`,
`x = x xor (x >> 15)`, `x = x *w 0x85EBCA77`, `x = x xor (x >> 13)`; the result
is the `i32` with the bits of `x`. Different `i` give different keys.

**First state.** For `i` from 0 to 99,999: `key(i + bias)` gets the value
`i * 17 % 1000 + 1 + bias` and goes to `live[i]`. `lookup[i]` is
`key(100000 + i + bias)` if `i % 4` is 0, which is not in the map, and
`key(i + bias)` otherwise. Then `lookup` is shuffled and after it `live`, with
one `rng` for both: `rng = 123456789 + bias` (`i64`); for `s` from 99,999 down
to 1, `rng = (rng * 1103515245 + 12345) % 2147483647`, and the places `s` and
`rng % (s + 1)` change their keys.

**Frame `n`**, with `offset = n * 10000 % 100000`, all numbers `i64`:

1. Look up. `looked = 0`, `found = 0`. For each key of `lookup` in order:
   `looked = (looked *w 31) +w v`, where `v` is its value, or `n` if the map
   does not have it. `found` counts the keys that it has.
2. Replace. `replaced = 0`. For `k` from 0 to 9,999, with
   `q = live[(offset + 10000 + k) % 100000]`: the value of `q` becomes
   `(q *w 7) +w (n + k)`, and `replaced = replaced +w` the old value.
3. Remove. `removed = 0`. For `k` from 0 to 9,999: the key
   `live[(offset + k) % 100000]` leaves the map, and `removed = removed +w` its
   value.
4. Put back. For `k` from 0 to 9,999, with
   `q = live[(offset + (9999 - k)) % 100000]`: `q` is added with the value
   `removed +w ((q *w 3) +w (n + k))`.
5. Change all. `sum = 0`. Every value of the map becomes itself
   `+w (n % 5 - 2)`, and `sum = sum +w` the new value. The order is that of the
   map.

All removals come before the first key is put back. Here `q` stands for the key
as an `i64`.

**Results of a frame:** `looked`, `found`, `replaced`, `removed`, `sum`.

**Last state:** the value of each key of `live`, in order.

**The same hash function (second table).** For a key with the bits `k` (`u32`):

    h = (k xor 0x83348E50) *w (k xor 0xEA583743)

It is the function that Chidoli's map uses for keys of at most 32 bits. That map
takes the upper bits of `h` as the place, since the lower ones are poor: the
lowest is always 0. Other maps take the lowest bits as the place and the highest
ones as a mark. So a map that wants 64 bits gets `r * (2^32 + 1)`, where `r` is
`h` with its four bytes in reverse order; both halves are `r`. A map that wants
32 bits gets `r` if it uses the lowest bits, and `h` if it uses the highest.
Which one a program gives is written beside its row.

With the 100,000 keys and 2^17 or 2^18 places, the lowest bits of that number
fill as many places as random numbers do, within 0.1%. `h` itself would fill
about a quarter and a sixth fewer.

| `k` | `h` | `r` |
| --- | --- | --- |
| 0x00000000 | 0xACD46EF0 | 0xF06ED4AC |
| 0x00000001 | 0x13F817E2 | 0xE217F813 |
| 0x00003039 | 0x666F9D0A | 0x0A9D6F66 |
| 0x7FFFFFFF | 0x9A613484 | 0x8434619A |
| 0x80000000 | 0x2CD46EF0 | 0xF06ED42C |
| 0xFFFFFFFF | 0x1A613484 | 0x8434611A |

**Build after a change:** the 7 in step 2 becomes 9, 11, 13 and so on.
