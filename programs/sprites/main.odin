package main

import "../common/run"

COUNT :: 64_000
FRAMES :: 1050
WIDTH :: 20
HEIGHT :: 12
TILE :: 8

Sprite :: struct {
	x, y, vx, vy, timer: i32,
	color:               u32,
}

Tile :: enum u8 {
	Floor,
	Wall,
	Nest,
}

Room :: [WIDTH * HEIGHT]Tile

// The functions of shared/sprites_draw.h.
Screen :: struct {}

Rect :: struct {
	x, y, width, height: i32,
	color:               u32,
}

foreign import objects "system:c"

@(default_calling_convention = "c")
foreign objects {
	sprites_open :: proc(width, height: i32) -> ^Screen ---
	sprites_draw :: proc(screen: ^Screen, rects: [^]Rect, count: i64) -> u64 ---
	sprites_hash :: proc(screen: ^Screen) -> u32 ---
	sprites_close :: proc(screen: ^Screen) ---
}

ROOM_TEXT ::
	"####################" +
	"#..................#" +
	"#.N..............N.#" +
	"#..................#" +
	"#....####..####....#" +
	"#....#........#....#" +
	"#....#........#....#" +
	"#....####..####....#" +
	"#..................#" +
	"#.N..............N.#" +
	"#..................#" +
	"####################"

read_room :: proc(text: string) -> (room: Room) {
	if len(text) != len(room) do panic("a room of another size")
	for i in 0 ..< len(text) {
		switch text[i] {
		case '#':
			room[i] = .Wall
		case 'N':
			room[i] = .Nest
		case:
			room[i] = .Floor
		}
	}
	return
}

next :: proc(rng: ^u32) -> u32 {
	rng^ ~= rng^ << 13
	rng^ ~= rng^ >> 17
	rng^ ~= rng^ << 5
	return rng^
}

first_state :: proc(bias: i64) -> []Sprite {
	sprites := make([]Sprite, COUNT)
	if sprites == nil do panic("no memory")
	rng := run.to_u32(run.add(2463534242, bias))
	for &s, n in sprites {
		i := i64(n)
		s.x = 16 + i32(next(&rng) % 128)
		s.y = 16 + i32(next(&rng) % 64)
		s.vx = run.add(i, bias) % 2 == 0 ? -1 : 1
		s.vy = run.add(i, bias) % 3 == 0 ? -1 : 1
		s.timer = i32(run.add(i, bias) % 16)
		s.color = run.to_u32(run.add(0x204060, run.mul(i, 2654435761) & 0x00ffffff))
	}
	return sprites
}

is_wall :: proc(room: ^Room, x, y: i32) -> bool {
	if x < 0 || y < 0 do return true
	column, row := x / TILE, y / TILE
	if column >= WIDTH || row >= HEIGHT do return true
	return room[row * WIDTH + column] == .Wall
}

update :: proc(s: ^Sprite, room: ^Room) {
	x := run.add_i32(s.x, s.vx)
	if is_wall(room, x, s.y) do s.vx = run.sub_i32(0, s.vx)
	else do s.x = x
	y := run.add_i32(s.y, s.vy)
	if is_wall(room, s.x, y) do s.vy = run.sub_i32(0, s.vy)
	else do s.y = y
	if s.timer > 0 {
		s.timer = run.sub_i32(s.timer, 1)
	} else {
		s.timer = 15
		s.color ~= 0x00102030
	}
}

step :: proc(sprites: []Sprite, room: ^Room, rects: ^[dynamic]Rect, screen: ^Screen) -> u64 {
	for &s in sprites do update(&s, room)
	clear(rects)
	for s in sprites {
		n, err := append(rects, Rect{x = s.x, y = s.y, width = 1, height = 1, color = s.color})
		if n != 1 || err != nil do panic("no memory")
	}
	return sprites_draw(screen, raw_data(rects^), i64(len(rects)))
}

put_state :: proc(sprites: []Sprite, screen: ^Screen) {
	for s in sprites {
		for v in ([?]i32{s.x, s.y, s.vx, s.vy, s.timer}) do run.bench_put_i64(i64(v))
		run.bench_put_i64(i64(s.color))
	}
	run.bench_put_i64(i64(sprites_hash(screen)))
}

main :: proc() {
	room := read_room(ROOM_TEXT)
	screen := sprites_open(WIDTH * TILE, HEIGHT * TILE)
	if screen == nil do panic("no screen")
	defer sprites_close(screen)
	rects, err := make([dynamic]Rect, 0, COUNT)
	if err != nil do panic("no memory")
	defer delete(rects)
	sprites := first_state(run.bench_bias())
	defer delete(sprites)
	results: [FRAMES]u64
	for frame in i64(0) ..< FRAMES {
		run.bench_start(frame)
		results[frame] = step(sprites, &room, &rects, screen)
		due := i64(run.bench_stop())
		if due == 0 do continue
		for r in results[frame + 1 - due:frame + 1] do run.bench_put_i64(i64(r))
		put_state(sprites, screen)
	}
	run.bench_finish()
}
