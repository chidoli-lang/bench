// See programs/instructions.sh. The same in each language.
package main

import "../particles_lanes/lanes"

foreign {
	guarantee_case :: proc() -> i32 ---
	guarantee_value :: proc() -> i64 ---
	guarantee_answer :: proc(v: i64) ---
}

COUNT :: 1000

// Each has code of its own, which programs/instructions.sh reads.
advance :: #force_no_inline proc(x: []f32, v: []f32) {
	for i in 0 ..< len(x) do x[i] += v[i] * 0.25
}

back :: #force_no_inline proc(x: []f32, v: []f32) {
	for i := 0; i + lanes.LANES <= len(x); i += lanes.LANES {
		lanes.store(x, i, lanes.load(x, i) - lanes.load(v, i))
	}
}

larger :: #force_no_inline proc(p: []u32, q: []u32) {
	for i in 0 ..< len(p) do p[i] = max(p[i], q[i])
}

mix :: #force_no_inline proc(p: []u32, q: []u32, r: []u32) {
	for i in 0 ..< len(p) do p[i] = p[i] ~ q[i] ~ r[i]
}

chain :: #force_no_inline proc(y: []u64, first: u64) -> u64 {
	h := first
	for k in y do h = (h >> (k & 63)) ~ (k & ~h)
	return h
}

x, v: [COUNT]f32
p, q, r: [COUNT]u32
y: [COUNT]u64

main :: proc() {
	from := guarantee_value()
	for k in 0 ..< COUNT {
		i := i64(k)
		x[k] = f32(i + from)
		v[k] = f32(i % 7)
		p[k] = u32((i * 37 + from) % 1000)
		q[k] = u32(i * 91 % 1000)
		r[k] = u32(i + from)
		y[k] = u64(i + from) * 1234567890123
	}
	n := int(guarantee_case())
	advance(x[:n], v[:])
	back(x[:n], v[:])
	larger(p[:n], q[:])
	sum: i64
	for i in 0 ..< COUNT do sum += i64(x[i] * 4) + i64(p[i])
	guarantee_answer(sum)
	mix(p[:n], q[:], r[:])
	sum = 0
	for a in p do sum += i64(a)
	guarantee_answer(sum)
	guarantee_answer(i64(chain(y[:n], 1) >> 1))
}
