const std = @import("std");
const pools = @import("pool.zig");

// The functions of pool_steps.h.
extern fn step_next() i32;
extern fn step_handle() i64;
extern fn step_value() i64;
extern fn step_object(hp: i64, x: f32, y: f32, vx: f32, vy: f32) void;

fn rest(v: i64, n: i64) f32 {
    return @floatFromInt(@rem(v, n));
}

const Entity = struct { x: f32, y: f32, vx: f32, vy: f32, hp: i64 };

pub fn main() !void {
    const gpa = std.heap.c_allocator;
    var pool: pools.Pool(Entity) = try .initRoom(gpa, 160_000);
    defer pool.deinit(gpa);
    const handles = try gpa.alloc(pools.Handle, 900_000);
    defer gpa.free(handles);
    while (true) {
        switch (step_next()) {
            0 => return,
            1 => {
                const v = step_value();
                handles[@intCast(step_handle())] = try pool.insert(.{
                    .x = rest(v, 4096),
                    .y = rest(v, 1021),
                    .vx = rest(v, 509),
                    .vy = rest(v, 251),
                    .hp = v,
                });
            },
            2 => if (pool.get(handles[@intCast(step_handle())])) |e| step_object(e.hp, e.x, e.y, e.vx, e.vy),
            3 => if (pool.remove(handles[@intCast(step_handle())])) |e| step_object(e.hp, e.x, e.y, e.vx, e.vy),
            else => {
                var objects = pool.iterator();
                while (objects.next()) |e| step_object(e.hp, e.x, e.y, e.vx, e.vy);
            },
        }
    }
}
