// The room of the pool of `spawn` is a u32. programs/guarantees.sh compiles this with a number
// that fits, and with one that does not.
const std = @import("std");
const pools = @import("pool");

pub fn main() !void {
    var pool: pools.Pool(i64) = try .initRoom(std.heap.c_allocator, @import("options").room);
    for (0..100) |_| _ = try pool.insert(1);
    std.process.exit(100);
}
