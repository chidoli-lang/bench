const std = @import("std");
const run = @import("run");

const count = 1_000_000;
const frames = 1050;
const dt: f32 = 0.016;

const Particle = struct { px: f32, py: f32, vx: f32, vy: f32, mass: f32, kind: u8, tag: i64 };
const Particles = std.MultiArrayList(Particle);

fn float(n: i64) f32 {
    return @floatFromInt(n);
}

fn firstState(gpa: std.mem.Allocator, bias: i64) !Particles {
    var ps = try Particles.initCapacity(gpa, count);
    for (0..count) |n| {
        const i: i64 = @intCast(n);
        ps.appendAssumeCapacity(.{
            .px = float(i + bias) * 0.25,
            .py = float(i + bias) * 0.125,
            .vx = float(@rem(i, 1024) + bias) * 0.5 + 0.1,
            .vy = float(@rem(i, 512) + bias) * 0.25 + 1.0,
            .mass = 1.0,
            .kind = @intCast(n % 4),
            .tag = i,
        });
    }
    return ps;
}

fn step(ps: Particles.Slice) void {
    for (ps.items(.px), ps.items(.py), ps.items(.vx), ps.items(.vy)) |*px, *py, vx, vy| {
        px.* += vx * dt;
        py.* += vy * dt;
    }
}

fn putState(ps: Particles.Slice) void {
    for (0..ps.len) |i| {
        const p = ps.get(i);
        run.bench_put_f32(p.px);
        run.bench_put_f32(p.py);
        run.bench_put_f32(p.vx);
        run.bench_put_f32(p.vy);
        run.bench_put_f32(p.mass);
        run.bench_put_i64(p.kind);
        run.bench_put_i64(p.tag);
    }
}

pub fn main() !void {
    const gpa = std.heap.c_allocator;
    var ps = try firstState(gpa, run.bench_bias());
    defer ps.deinit(gpa);
    for (0..frames) |frame| {
        const start = run.bench_clock();
        step(ps.slice());
        const end = run.bench_clock();
        if (run.bench_frame(@intCast(frame), end - start) != 0) putState(ps.slice());
    }
    run.bench_end();
}
