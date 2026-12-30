const std = @import("std");
const task = @import("task");

pub fn main() !void {
    try task.play(std.AutoHashMapUnmanaged(i32, i64));
}
