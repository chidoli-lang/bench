const std = @import("std");
const run = @import("run");

const count = 500_003;
const frames = 1050;
const dt: f32 = 0.016;

const lanes = 8;
const Lanes = @Vector(lanes, f32);

const Post = struct { x: f32, y: f32, r: f32 };
const posts = [_]Post{ .{ .x = 4, .y = 2, .r = 3 }, .{ .x = 12, .y = 6, .r = 4 } };

const Particle = struct { x: f32, y: f32, vx: f32, vy: f32 };
const Particles = std.MultiArrayList(Particle);

fn draw(rng: *i64, m: i64) f32 {
    rng.* = @rem(rng.* * 1103515245 + 12345, 2147483647);
    return @as(f32, @floatFromInt(@rem(rng.*, m))) * 0.0009765625;
}

fn firstState(gpa: std.mem.Allocator, bias: i64) !Particles {
    var ps = try Particles.initCapacity(gpa, count);
    var rng = 246813579 + bias;
    for (0..count) |_| {
        const x = draw(&rng, 16384);
        const y = draw(&rng, 8192);
        const vx = draw(&rng, 4096) + 0.25;
        const vy = draw(&rng, 1024) + 0.25;
        ps.appendAssumeCapacity(.{ .x = x, .y = y, .vx = vx, .vy = vy });
    }
    return ps;
}

fn touches(post: Post, x: f32, y: f32) bool {
    const dx = x - post.x;
    const dy = y - post.y;
    return dx * dx + dy * dy < post.r * post.r;
}

fn touchesLanes(post: Post, x: Lanes, y: Lanes) @Vector(lanes, bool) {
    const dx = x - @as(Lanes, @splat(post.x));
    const dy = y - @as(Lanes, @splat(post.y));
    return dx * dx + dy * dy < @as(Lanes, @splat(post.r * post.r));
}

fn step(ps: Particles.Slice) void {
    const xs = ps.items(.x);
    const ys = ps.items(.y);
    const vxs = ps.items(.vx);
    const vys = ps.items(.vy);
    const all_dt: Lanes = @splat(dt);
    var i: usize = 0;
    while (i + lanes <= xs.len) : (i += lanes) {
        const vx: Lanes = vxs[i..][0..lanes].*;
        const vy: Lanes = vys[i..][0..lanes].*;
        const x = @as(Lanes, xs[i..][0..lanes].*) + vx * all_dt;
        const y = @as(Lanes, ys[i..][0..lanes].*) + vy * all_dt;
        var hit: @Vector(lanes, bool) = @splat(false);
        for (posts) |post| hit |= touchesLanes(post, x, y);
        xs[i..][0..lanes].* = x;
        ys[i..][0..lanes].* = y;
        vxs[i..][0..lanes].* = @select(f32, hit, -vx, vx);
        vys[i..][0..lanes].* = @select(f32, hit, -vy, vy);
    }
    for (xs[i..], ys[i..], vxs[i..], vys[i..]) |*x, *y, *vx, *vy| {
        x.* += vx.* * dt;
        y.* += vy.* * dt;
        var hit = false;
        for (posts) |post| {
            if (touches(post, x.*, y.*)) hit = true;
        }
        if (hit) {
            vx.* = -vx.*;
            vy.* = -vy.*;
        }
    }
}

fn putState(ps: Particles.Slice) void {
    for (0..ps.len) |i| {
        const p = ps.get(i);
        run.bench_put_f32(p.x);
        run.bench_put_f32(p.y);
        run.bench_put_f32(p.vx);
        run.bench_put_f32(p.vy);
    }
}

pub fn main() !void {
    const gpa = std.heap.c_allocator;
    var ps = try firstState(gpa, run.bench_bias());
    defer ps.deinit(gpa);
    const columns = ps.slice();
    for (0..frames) |frame| {
        run.bench_start(@intCast(frame));
        step(columns);
        if (run.bench_stop() != 0) putState(columns);
    }
    run.bench_finish();
}
