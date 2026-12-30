const std = @import("std");
const test_map = @import("test_map");

pub fn main() !void {
    try test_map.play(std.AutoHashMapUnmanaged(i32, i64), std.hash_map.AutoContext(i32));
}
