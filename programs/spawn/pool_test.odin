package main

import hm "core:container/handle_map"

foreign import objects "system:c"

// The functions of pool_steps.h.
@(default_calling_convention = "c")
foreign objects {
	step_next :: proc() -> i32 ---
	step_handle :: proc() -> i64 ---
	step_value :: proc() -> i64 ---
	step_object :: proc(hp: i64, x, y, vx, vy: f32) ---
}

COUNT :: 160_000

Handle :: hm.Handle64

Entity :: struct {
	handle:       Handle,
	x, y, vx, vy: f32,
	hp:           i64,
}

Pool :: hm.Static_Handle_Map(COUNT + 1, Entity, Handle)

main :: proc() {
	pool := new(Pool)
	defer free(pool)
	handles := make([]Handle, 900_000)
	defer delete(handles)
	if pool == nil || handles == nil do panic("no memory")
	for {
		switch step_next() {
		case 0:
			return
		case 1:
			v := step_value()
			e := Entity {
				x  = f32(v % 4096),
				y  = f32(v % 1021),
				vx = f32(v % 509),
				vy = f32(v % 251),
				hp = v,
			}
			h, ok := hm.add(pool, e)
			if !ok do panic("the pool is full")
			handles[step_handle()] = h
		case 2:
			if e, ok := hm.get(pool, handles[step_handle()]); ok do step_object(e.hp, e.x, e.y, e.vx, e.vy)
		case 3:
			h := handles[step_handle()]
			e, ok := hm.get(pool, h)
			if ok do step_object(e.hp, e.x, e.y, e.vx, e.vy)
			if hm.remove(pool, h) != ok do panic("get and remove differ")
		case:
			all := hm.iterator_make(pool)
			for e, _ in hm.iterate(&all) do step_object(e.hp, e.x, e.y, e.vx, e.vy)
		}
	}
}
