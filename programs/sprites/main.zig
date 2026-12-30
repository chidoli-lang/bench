const std = @import("std");
const run = @import("run");

const count = 64_000;
const frames = 1050;
const width = 20;
const height = 12;
const tile_size = 8;

const Sprite = struct { x: i32, y: i32, vx: i32, vy: i32, timer: i32, color: u32 };

const Tile = enum { floor, wall, nest };
const Room = [width * height]Tile;

// The functions of shared/sprites_draw.h.
const Screen = opaque {};
const Rect = extern struct { x: i32, y: i32, width: i32, height: i32, color: u32 };
extern fn sprites_open(width: i32, height: i32) ?*Screen;
extern fn sprites_draw(screen: *Screen, rects: [*]const Rect, count: i64) u64;
extern fn sprites_hash(screen: *const Screen) u32;
extern fn sprites_close(screen: *Screen) void;

const room_text =
    "####################" ++
    "#..................#" ++
    "#.N..............N.#" ++
    "#..................#" ++
    "#....####..####....#" ++
    "#....#........#....#" ++
    "#....#........#....#" ++
    "#....####..####....#" ++
    "#..................#" ++
    "#.N..............N.#" ++
    "#..................#" ++
    "####################";

fn readRoom(text: *const [width * height]u8) Room {
    var room: Room = undefined;
    for (&room, text) |*tile, c| {
        tile.* = switch (c) {
            '#' => .wall,
            'N' => .nest,
            else => .floor,
        };
    }
    return room;
}

fn next(rng: *u32) u32 {
    rng.* ^= rng.* << 13;
    rng.* ^= rng.* >> 17;
    rng.* ^= rng.* << 5;
    return rng.*;
}

fn firstState(gpa: std.mem.Allocator, bias: i64) ![]Sprite {
    const sprites = try gpa.alloc(Sprite, count);
    var rng: u32 = @intCast(2463534242 + bias);
    for (sprites, 0..) |*s, n| {
        const i: i64 = @intCast(n);
        const x: i32 = @intCast(16 + next(&rng) % 128);
        const y: i32 = @intCast(16 + next(&rng) % 64);
        s.* = .{
            .x = x,
            .y = y,
            .vx = if (@rem(i + bias, 2) == 0) -1 else 1,
            .vy = if (@rem(i + bias, 3) == 0) -1 else 1,
            .timer = @intCast(@rem(i + bias, 16)),
            .color = @intCast(0x204060 + ((i * 2654435761) & 0x00ffffff)),
        };
    }
    return sprites;
}

fn isWall(room: *const Room, x: i32, y: i32) bool {
    if (x < 0 or y < 0) return true;
    const column: usize = @intCast(@divTrunc(x, tile_size));
    const row: usize = @intCast(@divTrunc(y, tile_size));
    if (column >= width or row >= height) return true;
    return room[row * width + column] == .wall;
}

fn update(s: *Sprite, room: *const Room) void {
    const x = s.x + s.vx;
    if (isWall(room, x, s.y)) s.vx = -s.vx else s.x = x;
    const y = s.y + s.vy;
    if (isWall(room, s.x, y)) s.vy = -s.vy else s.y = y;
    if (s.timer > 0) {
        s.timer -= 1;
    } else {
        s.timer = 15;
        s.color ^= 0x00102030;
    }
}

fn step(sprites: []Sprite, room: *const Room, rects: *std.ArrayList(Rect), screen: *Screen) u64 {
    for (sprites) |*s| update(s, room);
    rects.clearRetainingCapacity();
    for (sprites) |s| {
        rects.appendAssumeCapacity(.{ .x = s.x, .y = s.y, .width = 1, .height = 1, .color = s.color });
    }
    return sprites_draw(screen, rects.items.ptr, @intCast(rects.items.len));
}

fn putState(sprites: []const Sprite, screen: *const Screen) void {
    for (sprites) |s| {
        run.bench_put_i64(s.x);
        run.bench_put_i64(s.y);
        run.bench_put_i64(s.vx);
        run.bench_put_i64(s.vy);
        run.bench_put_i64(s.timer);
        run.bench_put_i64(s.color);
    }
    run.bench_put_i64(sprites_hash(screen));
}

pub fn main() !void {
    const gpa = std.heap.c_allocator;
    const room = readRoom(room_text);
    const screen = sprites_open(width * tile_size, height * tile_size) orelse return error.NoScreen;
    defer sprites_close(screen);
    var rects: std.ArrayList(Rect) = try .initCapacity(gpa, count);
    defer rects.deinit(gpa);
    const sprites = try firstState(gpa, run.bench_bias());
    defer gpa.free(sprites);
    var results: [frames]u64 = undefined;
    for (0..frames) |frame| {
        run.bench_start(@intCast(frame));
        results[frame] = step(sprites, &room, &rects, screen);
        const due: usize = @intCast(run.bench_stop());
        if (due == 0) continue;
        for (results[frame + 1 - due .. frame + 1]) |r| run.bench_put_i64(@bitCast(r));
        putState(sprites, screen);
    }
    run.bench_finish();
}
