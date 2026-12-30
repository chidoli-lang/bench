package main

import "../common/run"

COUNT :: 1_000_000
FRAMES :: 1050
DT :: f32(0.016)

Particle :: struct {
	px, py, vx, vy, mass: f32,
	kind:                 u8,
	tag:                  i64,
}

first_state :: proc(bias: i64) -> #soa[]Particle {
	ps, err := make(#soa[]Particle, COUNT)
	if err != nil do panic("no memory")
	for n in 0 ..< len(ps) {
		i := i64(n)
		ps[n] = Particle {
			px   = f32(run.add(i, bias)) * 0.25,
			py   = f32(run.add(i, bias)) * 0.125,
			vx   = f32(run.add(i % 1024, bias)) * 0.5 + 0.1,
			vy   = f32(run.add(i % 512, bias)) * 0.25 + 1.0,
			mass = 1,
			kind = u8(i % 4),
			tag  = i,
		}
	}
	return ps
}

step :: proc(ps: #soa[]Particle) {
	for i in 0 ..< len(ps) {
		ps[i].px += ps[i].vx * DT
		ps[i].py += ps[i].vy * DT
	}
}

put_state :: proc(ps: #soa[]Particle) {
	for i in 0 ..< len(ps) {
		p := ps[i]
		run.bench_put_f32(p.px)
		run.bench_put_f32(p.py)
		run.bench_put_f32(p.vx)
		run.bench_put_f32(p.vy)
		run.bench_put_f32(p.mass)
		run.bench_put_i64(i64(p.kind))
		run.bench_put_i64(p.tag)
	}
}

main :: proc() {
	ps := first_state(run.bench_bias())
	defer delete(ps)
	for frame in i64(0) ..< FRAMES {
		start := run.bench_clock()
		step(ps)
		end := run.bench_clock()
		if run.bench_frame(frame, end - start) != 0 do put_state(ps)
	}
	run.bench_end()
}
