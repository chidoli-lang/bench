const std = @import("std");

// The map of the first table, with the usual hash function.
pub const Map = std.AutoHashMapUnmanaged(i32, i64);
