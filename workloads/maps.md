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
`rng % (s + 1)` change their keys. Last, `turn[k] = k` for `k` from 0 to 9,999
is shuffled in the same way with the same `rng`, for `s` from 9,999 down to 1.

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
   `q = live[(offset + turn[k]) % 100000]`: `q` is added with the value
   `removed +w ((q *w 3) +w (n + k))`.
5. Change all. `sum = 0`. Every value of the map becomes itself
   `+w (n % 5 - 2)`, and `sum = sum +w` the new value. The order is that of the
   map.

All removals come before the first key is put back, and `turn` gives the keys
put back an order that has nothing to do with the one of the removals. Here `q`
stands for the key as an `i64`.

**Results of a frame:** `looked`, `found`, `replaced`, `removed`, `sum`.

**Last state:** the value of each key of `live`, in order.

**What the map answers.**

| Call | If the key is there | If it is not |
| --- | --- | --- |
| look up | its value | "not there"; the program goes on, and nothing has changed |
| replace | the old value; the key has the new one | "not there"; in a frame it always is |
| remove | the value it had | "not there"; the program goes on, and nothing has changed |
| add | not asked for: in a frame it never is | the key is there with the value |

A frame never has more than 100,000 keys. A map takes more and grows when it has to,
or, if it has room for a fixed number, stops the program at the next one and says that
it is full.

A program may use a call for "replace" that would add a missing key, since in a frame
none is missing.

**Inside a map** the hash function wraps, and so does the distance from one place to
another in a table that is searched in a circle: `(b -w a) and (places - 1)`, with
`u32` numbers. This holds for the maps written by hand as for that of Chidoli.

**The same hash function (second table).** For a key with the bits `k` (`u32`):

    h = (k xor 0x83348E50) *w (k xor 0xEA583743)

It is the function that Chidoli's map uses for keys of at most 32 bits. That map
takes the highest bits of `h` as the place, since the lower ones are poor: the
lowest is always 0. Other maps take other bits, so a map gets the form that
suits it. `r` is `h` with its four bytes in reverse order.

| The map finds the place by | 32 bits wanted | 64 bits wanted |
| --- | --- | --- |
| the highest bits | `h` | `h * (2^32 + 1)` |
| the lowest bits, or the remainder of a division | `r` | `r * (2^32 + 1)` |

Both halves of the 64 bits are the same, so a map that combines the halves with
`xor` cannot be used in this table. The row of each program says which bits its
map uses, for the place and for a mark if it has one, with the place in the
source of the library, and which form it gets.

How many different places the 100,000 keys get, beside the median of random
numbers made 20 times:

| Places | Random, by the lowest bits; by the highest | Lowest bits of `r` | Highest bits of `h` | Lowest bits of `h` | Highest bits of `r` |
| --- | --- | --- | --- | --- | --- |
| 2^17 | 69,971; 69,993 | 70,007 | 70,086 | 51,371 | 51,178 |
| 2^18 | 83,129; 83,121 | 83,090 | 83,319 | 69,971 | 69,797 |

The first two pairs are what the table above gives; the last two show why it
matters. With the remainder by 107,897, a prime number, it is 65,243 places, and
65,197 with random numbers; with 100,003 it is 63,175, and 63,174.5 with random
numbers.

**Marks.** Many maps keep a few more bits of each hash value, often the highest
7 of 64, and compare a key only if they are the same. Good places are not enough
there: if the mark depends on the place, keys that meet have the same mark, and
the map compares many keys in vain. So three rates are counted, each as how
often two marks are the same, in hundredths of 1 in 128, which is what random
marks give (100):

- *place*: two keys of the map with the same place;
- *missing*: a key that is not in the map, and one in the map with its place;
- *false*: all marks that do not belong to the key and that the lookups of a
  frame look at, in a table that reads 16 marks at once. For tables that read 8 or
  one at a time it is 100 and 101, and 100 and 101 with random numbers.

| 2^17 places, lowest bits, mark from the highest 7 | Rarest and commonest mark | Place | Missing | False |
| --- | --- | --- | --- | --- |
| random numbers, 20 times: least, median, most | 710, 715.5, 724 and 838, 852, 883 | 92, 99, 109 | 85, 103, 111 | 97, 100, 102 |
| `r * (2^32 + 1)` | 693 and 845 | 107 | 107 | 100 |
| `h * 2^32 + r`, **not used** | 719 and 851 | 12,800 | 12,800 | 1,227 |

The last row shows why the marks alone say little: they are spread as well as
random ones, and still two keys that meet always have the same. All numbers,
also for 2^18 places, are in [maps_hash_quality.txt](maps_hash_quality.txt),
which `reference/maps_hash_quality.c` prints. The form for the highest bits has
no mark there; a map that has one and takes the highest bits as the place is
counted before it gets a form.

**A whole hash value as the mark.** The `std::unordered_map` of libc++ (on the Mac) keeps
the whole value and compares a key only if it is the same. With `r * (2^32 + 1)` 7 pairs
of the 100,000 keys have the same value, and one missing key has that of a key of the
map. Such a pair can cost a lookup one more comparison of two `i32`; how often the
lookups of a frame meet one is not counted. With 64 random bits there was no such
pair in 20 times, and with 32 random bits 18 and 7 in 20 times together, at most 3 and
2 in one. The limits below compare with random numbers and say nothing where those give
0, so these numbers are published and have no limit.

**Before a program of the second table is measured**, all of this is counted
with the number of places, the bits and the size of the groups of its own map,
and published. The form is good enough if, compared with the median of random
numbers made 20 times, it uses at least 99% of the places, no mark is rarer than
0.9 times or commoner than 1.1 times, and none of the three rates is more than
1.25 times as high. Otherwise the map gets another form, which is written here,
or no row. `reference/maps_hash_quality.c` fails if a form of the table above
misses one of these limits with 17 or 18 bits, or with the remainder by 107,897 or
100,003. These are the numbers that the maps of the programs have; `programs/test.sh`
compares them.
For other numbers of places this has to be counted. Like the other limits of
METHOD.md, these are settled before the review begins.

**Test.** The checksum does not depend on the hash function, so each program of
the second table is tested alone: the function that it gives to its map, or the
one built into the map, must give the values in [maps_hash.txt](maps_hash.txt).
Each line there has a key and then, in hexadecimal, `h`, `r`, `h * (2^32 + 1)`
and `r * (2^32 + 1)`; the column that counts is the form which the map gets.

**Build after a change:** the 7 in step 2 becomes 9, 11, 13 and so on.
