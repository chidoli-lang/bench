const std = @import("std");
const pools = @import("pool.zig");

// The functions of pool_steps.h.
extern fn step_next() i32;
extern fn step_handle() i64;
extern fn step_value() i64;
extern fn step_object(hp: i64, x: f32) void;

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
                const x: f32 = @floatFromInt(@rem(v, 4096));
                handles[@intCast(step_handle())] = try pool.insert(.{ .x = x, .y = 0, .vx = 0, .vy = 0, .hp = v });
            },
            2 => if (pool.get(handles[@intCast(step_handle())])) |e| step_object(e.hp, e.x),
            3 => if (pool.remove(handles[@intCast(step_handle())])) |e| step_object(e.hp, e.x),
            else => {
                var objects = pool.iterator();
                while (objects.next()) |e| step_object(e.hp, e.x);
            },
        }
    }
}
