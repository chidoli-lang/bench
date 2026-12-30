const std = @import("std");
const task = @import("task");

// The functions of map_steps.h.
extern fn step_next() i32;
extern fn step_key() i32;
extern fn step_value() i64;
extern fn step_answer(v: i64) void;

// Does the steps of map_steps.c with the map of the measured program.
pub fn play(Map: type, Context: type) !void {
    const gpa = std.heap.c_allocator;
    var map = try task.newMap(Map, gpa);
    defer map.deinit(gpa);
    while (true) {
        const what = step_next();
        const key = step_key();
        switch (what) {
            0 => return,
            1 => if (map.get(key)) |v| step_answer(v),
            2 => if (map.getPtr(key)) |v| {
                step_answer(v.*);
                v.* = step_value();
            },
            3 => if (map.fetchRemove(key)) |entry| step_answer(entry.value),
            4 => try map.put(gpa, key, step_value()),
            5 => {
                var values = map.valueIterator();
                while (values.next()) |v| {
                    v.* +%= step_value();
                    step_answer(v.*);
                }
            },
            6 => step_answer(map.capacity()),
            else => step_answer(@bitCast((Context{}).hash(key))),
        }
    }
}
