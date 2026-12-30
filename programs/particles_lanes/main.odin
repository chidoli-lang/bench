package main

import "../common/run"
import "base:intrinsics"
import "core:simd"

COUNT :: 500_003
FRAMES :: 1050
DT :: f32(0.016)
LANES :: 8

Post :: struct {
	x, y, r: f32,
}

POSTS :: [2]Post{{4, 2, 3}, {12, 6, 4}}

Particle :: struct {
	x, y, vx, vy: f32,
}

draw :: proc(rng: ^i64, m: i64) -> f32 {
	rng^ = run.add(run.mul(rng^, 1103515245), 12345) % 2147483647
	return f32(rng^ % m) * 0.0009765625
}

first_state :: proc(bias: i64) -> #soa[]Particle {
	ps, err := make(#soa[]Particle, COUNT)
	if err != nil do panic("no memory")
	rng := run.add(246813579, bias)
	for i in 0 ..< len(ps) {
		ps[i].x = draw(&rng, 16384)
		ps[i].y = draw(&rng, 8192)
		ps[i].vx = draw(&rng, 4096) + 0.25
		ps[i].vy = draw(&rng, 1024) + 0.25
	}
	return ps
}

// The slice stops the program if one of the eight elements from i on is outside.
load :: #force_inline proc(xs: []f32, i: int) -> simd.f32x8 {
	return intrinsics.unaligned_load((^simd.f32x8)(raw_data(xs[i:i + LANES])))
}

store :: #force_inline proc(xs: []f32, i: int, v: simd.f32x8) {
	intrinsics.unaligned_store((^simd.f32x8)(raw_data(xs[i:i + LANES])), v)
}

touches :: #force_inline proc(post: Post, x, y: f32) -> bool {
	dx, dy := x - post.x, y - post.y
	return dx * dx + dy * dy < post.r * post.r
}

touches_lanes :: #force_inline proc(post: Post, x, y: simd.f32x8) -> simd.u32x8 {
	dx, dy := x - simd.f32x8(post.x), y - simd.f32x8(post.y)
	return simd.lanes_lt(dx * dx + dy * dy, simd.f32x8(post.r * post.r))
}

step :: proc(ps: #soa[]Particle) {
	n := len(ps)
	xs, ys, vxs, vys := ps.x[:n], ps.y[:n], ps.vx[:n], ps.vy[:n]
	i := 0
	for ; i + LANES <= n; i += LANES {
		vx, vy := load(vxs, i), load(vys, i)
		x := load(xs, i) + vx * simd.f32x8(DT)
		y := load(ys, i) + vy * simd.f32x8(DT)
		hit: simd.u32x8
		for post in POSTS do hit |= touches_lanes(post, x, y)
		store(xs, i, x)
		store(ys, i, y)
		store(vxs, i, simd.select(hit, -vx, vx))
		store(vys, i, simd.select(hit, -vy, vy))
	}
	for ; i < n; i += 1 {
		p := &ps[i]
		p.x += p.vx * DT
		p.y += p.vy * DT
		hit := false
		for post in POSTS do hit |= touches(post, p.x, p.y)
		if hit {
			p.vx = -p.vx
			p.vy = -p.vy
		}
	}
}

put_state :: proc(ps: #soa[]Particle) {
	for i in 0 ..< len(ps) {
		p := ps[i]
		run.bench_put_f32(p.x)
		run.bench_put_f32(p.y)
		run.bench_put_f32(p.vx)
		run.bench_put_f32(p.vy)
	}
}

main :: proc() {
	ps := first_state(run.bench_bias())
	defer delete(ps)
	for frame in i64(0) ..< FRAMES {
		run.bench_start(frame)
		step(ps)
		if run.bench_stop() != 0 do put_state(ps)
	}
	run.bench_finish()
}
