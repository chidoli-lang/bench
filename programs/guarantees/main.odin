// See programs/guarantees.txt. The functions and types are those of the measured programs.
package main

import "../common/run"
import "../maps/keys"
import "../maps_same_hash/table"
import "../particles_lanes/lanes"
import "core:os"
import "core:simd"

foreign import objects "system:c"

@(default_calling_convention = "c")
foreign objects {
	guarantee_case :: proc() -> i32 ---
	guarantee_value :: proc() -> i64 ---
	guarantee_answer :: proc(v: i64) ---
	guarantee_use :: proc(p: rawptr) ---
}

Item :: struct {
	hp:  i64,
	pos: f64,
}

Order :: struct {
	price, amount: i64,
}

Tile :: enum u8 {
	Floor,
	Wall,
	Nest,
}

Row :: struct {
	x:    f32,
	kind: u8,
	tag:  i64,
}

N :: 4
MANY :: 20

check :: proc(what: i32, v: i64) -> (sum: i64) {
	fixed: [N]Item
	tiles: [240]Tile
	text := "abcd"
	longs, ints, items := make([]i64, N), make([]i32, N), make([]Item, N)
	numbers, floats := make([]i64, MANY), make([]f32, MANY)
	rows := run.make_columns(Row, N)
	if longs == nil || ints == nil || items == nil || numbers == nil || floats == nil do panic("the test has no memory")
	for i in 0 ..< N {
		x := i64(10 * i)
		fixed[i].hp, items[i].hp, longs[i], ints[i] = x, x, x, i32(x)
		rows[i] = Row{f32(x), u8(x), x}
	}
	for i in 0 ..< MANY do numbers[i], floats[i] = i64(i), f32(i)
	for i in 0 ..< len(tiles) do tiles[i] = Tile(i % 3)

	switch what {
	case 1:
		return run.add(min(i64) + 5 if v < 0 else max(i64) - 5, v)
	case 3:
		return run.mul(v, 4294967296)
	case 4:
		return i64(run.add_i32(min(i32) + 5 if v < 0 else max(i32) - 5, i32(v)))
	case 5:
		return i64(run.sub_i32(max(i32) - 5 if v < 0 else min(i32) + 5, i32(v)))
	case 6:
		return i64(run.sub_i32(0, i32(v)))
	case 8:
		return i64(run.to_u32(v))
	case 20:
		fixed[v].hp += 1
		return fixed[v].hp
	case 21:
		longs[v] += 1
		return longs[v]
	case 22:
		ints[v] += 1
		return i64(ints[v])
	case 23:
		items[v].hp += 1
		return items[v].hp
	case 24:
		rows[v].x += 1
		return i64(rows[v].x)
	case 25:
		rows[v].kind += 1
		return i64(rows[v].kind)
	case 26:
		rows[v].tag += 1
		return rows[v].tag
	case 27:
		return i64(tiles[v])
	case 28:
		return i64(text[v])
	case 29:
		return i64(simd.reduce_add_ordered(lanes.load(floats, int(v))))
	case 30:
		lanes.store(floats, int(v), simd.f32x8(100))
		for x in floats do sum += i64(x)
		return
	case 31:
		for x in numbers[v:][:8] do sum += x
		return
	case 32:
		for x in numbers[12:][:v] do sum += x
		return
	case 33:
		for x in longs[v:v + 2] do sum += x
		return
	case 40:
		list := make([]i64, v)
		if list == nil do panic("no memory")
		guarantee_use(raw_data(list))
		list[v - 1] = v
		return list[v - 1]
	case 42:
		m, err := make(keys.Map, v)
		if err != nil do panic("no memory")
		guarantee_use(&m)
		// Adding makes room when there is too little, so it is asked for before.
		if i64(cap(m)) < v do return -1
		for i in 0 ..< v do m[i32(i)] = i
		return i64(len(m))
	case 51:
		m, err := make(map[i64]Order, v)
		if err != nil do panic("no memory")
		guarantee_use(&m)
		if i64(cap(m)) < v do return -1
		for i in 0 ..< v do m[i] = Order{1, 1}
		return i64(len(m))
	case 43:
		t := table.make_table(int(v))
		guarantee_use(&t)
		for i in 0 ..< v do table.put(&t, i32(i), i)
		return i64(t.len)
	case 44, 47:
		list, err := make([dynamic]Item, 0, v if what == 44 else N)
		if err != nil do panic("no memory")
		guarantee_use(raw_data(list))
		if what == 44 && i64(cap(list)) < v do return -1
		for _ in 0 ..< v {
			n, append_err := append(&list, Item{hp = 1})
			if n != 1 || append_err != nil do panic("no memory")
		}
		for item in list do sum += item.hp
		return
	case 45:
		columns := run.make_columns(Row, int(v))
		guarantee_use(&columns)
		columns[v - 1].tag = v
		return columns[v - 1].tag
	}
	os.exit(3)
}

main :: proc() {
	what := guarantee_case()
	guarantee_answer(check(what, guarantee_value()))
}
