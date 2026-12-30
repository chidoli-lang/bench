// The keys of `maps` and their lists, for both tables.
package keys

import "../../common/run"

COUNT :: 100_000
BATCH :: COUNT / 10
FRAMES :: 1050

// The map of the first table.
Map :: map[i32]i64

Lists :: struct {
	lookup, live: []i32,
	turn:         []i64,
}

Results :: struct {
	looked, found, replaced, removed, sum: i64,
}

key_of :: proc(i: i64) -> i32 {
	x := run.to_u32(i) * 0x9E3779B1
	x ~= x >> 15
	x *= 0x85EBCA77
	x ~= x >> 13
	return i32(x)
}

first_value :: proc(i, bias: i64) -> i64 {
	return run.add(run.add(run.mul(i, 17) % 1000, 1), bias)
}

shuffle :: proc(list: []$T, rng: ^i64) {
	for s := i64(len(list) - 1); s > 0; s -= 1 {
		rng^ = run.add(run.mul(rng^, 1103515245), 12345) % 2147483647
		j := rng^ % run.add(s, 1)
		list[s], list[j] = list[j], list[s]
	}
}

make_lists :: proc(bias: i64) -> Lists {
	l := Lists {
		lookup = make([]i32, COUNT),
		live   = make([]i32, COUNT),
		turn   = make([]i64, BATCH),
	}
	if l.lookup == nil || l.live == nil || l.turn == nil do panic("no memory")
	for i in i64(0) ..< COUNT {
		key := key_of(run.add(i, bias))
		l.live[i] = key
		l.lookup[i] = i % 4 == 0 ? key_of(run.add(run.add(COUNT, i), bias)) : key
	}
	for k in i64(0) ..< BATCH do l.turn[k] = k
	rng := run.add(123456789, bias)
	shuffle(l.lookup, &rng)
	shuffle(l.live, &rng)
	shuffle(l.turn, &rng)
	return l
}

delete_lists :: proc(l: Lists) {
	delete(l.lookup)
	delete(l.live)
	delete(l.turn)
}

put_results :: proc(results: []Results) {
	for r in results {
		run.bench_put_i64(r.looked)
		run.bench_put_i64(r.found)
		run.bench_put_i64(r.replaced)
		run.bench_put_i64(r.removed)
		run.bench_put_i64(r.sum)
	}
}
