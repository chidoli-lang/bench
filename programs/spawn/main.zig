const std = @import("std");
const run = @import("run");
const pools = @import("pool.zig");

const count = 160_000;
const batch = count / 4;
const frames = 1050;
const dt: f32 = 0.016;

const Entity = struct { x: f32, y: f32, vx: f32, vy: f32, hp: i64 };
const Removed = struct { hp: i64 = 0, pos: f64 = 0 };

const World = struct {
    pool: pools.Pool(Entity),
    handles: []pools.Handle,
    order: []usize,
    turn: []usize,
};

fn float(n: i64) f32 {
    return @floatFromInt(n);
}

fn shuffle(list: []usize, rng: *i64) void {
    var s = list.len - 1;
    while (s > 0) : (s -= 1) {
        rng.* = @rem(rng.* * 1103515245 + 12345, 2147483647);
        const j: usize = @intCast(@rem(rng.*, @as(i64, @intCast(s)) + 1));
        std.mem.swap(usize, &list[s], &list[j]);
    }
}

fn firstState(gpa: std.mem.Allocator, bias: i64) !World {
    var w: World = .{
        .pool = try .initRoom(gpa, count),
        .handles = try gpa.alloc(pools.Handle, count),
        .order = try gpa.alloc(usize, count),
        .turn = try gpa.alloc(usize, batch),
    };
    for (w.handles, w.order, 0..) |*handle, *order, n| {
        const i: i64 = @intCast(n);
        const f = float(@rem(i * 13, 1000) + 1 + bias) * 0.04;
        handle.* = try w.pool.insert(.{
            .x = f,
            .y = f * 0.5,
            .vx = float(@rem(i, 9) - 4 + bias) * 0.1,
            .vy = float(@rem(i, 7) - 3 + bias) * 0.1,
            .hp = @rem(i, 50) + 10 + bias,
        });
        order.* = n;
    }
    for (w.turn, 0..) |*turn, k| turn.* = k;
    var rng = 987654321 + bias;
    shuffle(w.order, &rng);
    shuffle(w.turn, &rng);
    return w;
}

fn step(w: *World, n: usize) !Removed {
    const offset = n * batch % count;
    var removed: Removed = .{};
    for (0..batch) |k| {
        const i = w.order[(offset + k) % count];
        if (w.pool.remove(w.handles[i])) |e| {
            removed.hp += e.hp;
            removed.pos += e.x + e.y;
        }
    }

    const base = @rem(removed.hp, 100) + 10;
    for (w.turn, 0..) |turn, k| {
        const i = w.order[(offset + turn) % count];
        const f = float(@intCast((i + n) % 1000)) * 0.05;
        w.handles[i] = try w.pool.insert(.{
            .x = f,
            .y = f * 0.5,
            .vx = 0.25,
            .vy = -0.125,
            .hp = base + @as(i64, @intCast(k % 17)),
        });
    }

    var objects = w.pool.iterator();
    while (objects.next()) |e| {
        e.x += e.vx * dt;
        e.y += e.vy * dt;
        e.hp += 1;
    }
    return removed;
}

fn putState(w: *World) void {
    for (w.handles) |h| {
        const e = w.pool.get(h) orelse continue;
        run.bench_put_f32(e.x);
        run.bench_put_f32(e.y);
        run.bench_put_f32(e.vx);
        run.bench_put_f32(e.vy);
        run.bench_put_i64(e.hp);
    }
}

pub fn main() !void {
    const gpa = std.heap.c_allocator;
    var w = try firstState(gpa, run.bench_bias());
    defer {
        w.pool.deinit(gpa);
        gpa.free(w.handles);
        gpa.free(w.order);
        gpa.free(w.turn);
    }
    var results: [frames]Removed = undefined;
    for (0..frames) |frame| {
        run.bench_start(@intCast(frame));
        results[frame] = try step(&w, frame);
        const due: usize = @intCast(run.bench_stop());
        if (due == 0) continue;
        for (results[frame + 1 - due .. frame + 1]) |r| {
            run.bench_put_i64(r.hp);
            run.bench_put_f64(r.pos);
        }
        putState(&w);
    }
    run.bench_finish();
}
