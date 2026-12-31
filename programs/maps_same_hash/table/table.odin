// Counted as: pools and maps
// A map from i32 to i64 with room for a fixed number of keys, made after the one of
// Chidoli, as in table.h. Odin's own map takes no hash function from outside. The keys
// and the values lie in rows side by side; the last row moves to the place of a removed
// one. A table with at least twice as many places as rows holds the number of each row
// plus 1, or 0. A key is looked for from the place that the highest bits of its hash
// value give, one place after the other.
package table

import "base:intrinsics"

Table :: struct {
	places: []u32,
	keys:   []i32,
	values: []i64,
	len:    int,
	mask:   u32, // the number of places - 1
	shift:  u32, // 32 - its bits
}

make_table :: proc(room: int) -> Table {
	// Counted as: checks
	if room < 1 || room > int(max(i32) / 2) do panic("no map with this room")
	// Counted as: pools and maps
	shift := intrinsics.count_leading_zeros(u32(2 * room - 1))
	t := Table {
		mask  = max(u32) >> shift,
		shift = shift,
	}
	t.places = make([]u32, int(t.mask) + 1)
	t.keys = make([]i32, room)
	t.values = make([]i64, room)
	if t.places == nil || t.keys == nil || t.values == nil do panic("no memory")
	return t
}

delete_table :: proc(t: Table) {
	delete(t.places)
	delete(t.keys)
	delete(t.values)
}

// The hash function of the second table (workloads/maps.md): h.
hash :: #force_inline proc(key: i32) -> u32 {
	k := u32(key)
	return (k ~ 0x83348E50) * (k ~ 0xEA583743)
}

// The place of the key, or the free one where it would go.
@(private)
place_of :: #force_inline proc(t: ^Table, key: i32) -> u32 {
	place := hash(key) >> t.shift
	for t.places[place] != 0 && t.keys[t.places[place] - 1] != key do place = (place + 1) & t.mask
	return place
}

// The value of the key, or nil if it is not there.
find :: #force_inline proc(t: ^Table, key: i32) -> ^i64 {
	row := t.places[place_of(t, key)]
	return nil if row == 0 else &t.values[row - 1]
}

// Gives the key a value, also if it was there.
put :: #force_inline proc(t: ^Table, key: i32, value: i64) {
	place := place_of(t, key)
	row := t.places[place]
	if row == 0 {
		// Counted as: checks
		if t.len == len(t.keys) do panic("the map is full")
		// Counted as: pools and maps
		t.keys[t.len] = key
		t.len += 1
		row = u32(t.len)
		t.places[place] = row
	}
	t.values[row - 1] = value
}

// Gives the value that the key had. False if it was not there.
remove :: #force_inline proc(t: ^Table, key: i32) -> (removed: i64, ok: bool) {
	hole := place_of(t, key)
	entry := t.places[hole]
	if entry == 0 do return
	row := entry - 1
	t.len -= 1
	last := u32(t.len)
	removed = t.values[row]
	// Close the hole: a key moves there if its search would come across it.
	for place := (hole + 1) & t.mask; t.places[place] != 0; place = (place + 1) & t.mask {
		home := hash(t.keys[t.places[place] - 1]) >> t.shift
		if (hole - home) & t.mask < (place - home) & t.mask {
			t.places[hole] = t.places[place]
			hole = place
		}
	}
	t.places[hole] = 0
	if row != last {
		moved := t.keys[last]
		// The number of its row finds it, without reading the keys on the way.
		place := hash(moved) >> t.shift
		for t.places[place] != last + 1 do place = (place + 1) & t.mask
		t.places[place] = row + 1
		t.keys[row] = moved
		t.values[row] = t.values[last]
	}
	return removed, true
}
