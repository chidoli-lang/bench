package main

import "../common/run"
import hm "core:container/handle_map"

COUNT :: 160_000
BATCH :: COUNT / 4
FRAMES :: 1050
DT :: f32(0.016)

Handle :: hm.Handle64

Entity :: struct {
	handle:       Handle,
	x, y, vx, vy: f32,
	hp:           i64,
}

// The place 0 of this map never holds an object.
Pool :: hm.Static_Handle_Map(COUNT + 1, Entity, Handle)

Removed :: struct {
	hp:  i64,
	pos: f64,
}

World :: struct {
	pool:        ^Pool,
	handles:     []Handle,
	order, turn: []i64,
}

insert :: proc(pool: ^Pool, e: Entity) -> Handle {
	h, ok := hm.add(pool, e)
	if !ok do panic("the pool is full")
	return h
}

shuffle :: proc(list: []i64, rng: ^i64) {
	for s := i64(len(list) - 1); s > 0; s -= 1 {
		rng^ = run.add(run.mul(rng^, 1103515245), 12345) % 2147483647
		j := rng^ % run.add(s, 1)
		list[s], list[j] = list[j], list[s]
	}
}

first_state :: proc(bias: i64) -> World {
	w := World {
		pool    = new(Pool),
		handles = make([]Handle, COUNT),
		order   = make([]i64, COUNT),
		turn    = make([]i64, BATCH),
	}
	if w.pool == nil || w.handles == nil || w.order == nil || w.turn == nil do panic("no memory")
	for i in i64(0) ..< COUNT {
		f := f32(run.add(run.add(run.mul(i, 13) % 1000, 1), bias)) * 0.04
		w.handles[i] = insert(
			w.pool,
			Entity {
				x = f,
				y = f * 0.5,
				vx = f32(run.add(run.add(i % 9, -4), bias)) * 0.1,
				vy = f32(run.add(run.add(i % 7, -3), bias)) * 0.1,
				hp = run.add(run.add(i % 50, 10), bias),
			},
		)
		w.order[i] = i
	}
	for k in i64(0) ..< BATCH do w.turn[k] = k
	rng := run.add(987654321, bias)
	shuffle(w.order, &rng)
	shuffle(w.turn, &rng)
	return w
}

step :: proc(w: ^World, n: i64) -> (removed: Removed) {
	offset := run.mul(n, BATCH) % COUNT
	for k in i64(0) ..< BATCH {
		h := w.handles[w.order[run.add(offset, k) % COUNT]]
		if e, ok := hm.get(w.pool, h); ok {
			removed.hp = run.add(removed.hp, e.hp)
			removed.pos += f64(e.x + e.y)
			hm.remove(w.pool, h)
		}
	}

	base := run.add(removed.hp % 100, 10)
	for turn, k in w.turn {
		i := w.order[run.add(offset, turn) % COUNT]
		f := f32(run.add(i, n) % 1000) * 0.05
		w.handles[i] = insert(
			w.pool,
			Entity{x = f, y = f * 0.5, vx = 0.25, vy = -0.125, hp = run.add(base, i64(k % 17))},
		)
	}

	objects := hm.iterator_make(w.pool)
	for e, _ in hm.iterate(&objects) {
		e.x += e.vx * DT
		e.y += e.vy * DT
		e.hp = run.add(e.hp, 1)
	}
	return
}

put_state :: proc(w: ^World) {
	for h in w.handles {
		e := hm.get(w.pool, h) or_continue
		run.bench_put_f32(e.x)
		run.bench_put_f32(e.y)
		run.bench_put_f32(e.vx)
		run.bench_put_f32(e.vy)
		run.bench_put_i64(e.hp)
	}
}

main :: proc() {
	w := first_state(run.bench_bias())
	defer {
		free(w.pool)
		delete(w.handles)
		delete(w.order)
		delete(w.turn)
	}
	results: [FRAMES]Removed
	for frame in i64(0) ..< FRAMES {
		run.bench_start(frame)
		results[frame] = step(&w, frame)
		due := i64(run.bench_stop())
		if due == 0 do continue
		for r in results[frame + 1 - due:frame + 1] {
			run.bench_put_i64(r.hp)
			run.bench_put_f64(r.pos)
		}
		put_state(&w)
	}
	run.bench_finish()
}
