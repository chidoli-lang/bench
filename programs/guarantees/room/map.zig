// As pool.zig, for the map of `maps`.
const std = @import("std");
const hash = @import("hash");

pub fn main() !void {
    var map: hash.Map = .empty;
    try map.ensureTotalCapacity(std.heap.c_allocator, @import("options").room);
    for (0..100) |i| map.putAssumeCapacity(@intCast(i), 1);
    std.process.exit(100);
}
