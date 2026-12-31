// Counted as: pools and maps
const std = @import("std");

// The hash function of the second table (workloads/maps.md): r in both halves.
pub const SameHash = struct {
    pub fn hash(_: SameHash, key: i32) u64 {
        const k: u32 = @bitCast(key);
        const r: u64 = @byteSwap((k ^ 0x83348E50) *% (k ^ 0xEA583743));
        return r << 32 | r;
    }
    pub fn eql(_: SameHash, a: i32, b: i32) bool {
        return a == b;
    }
};

pub const Map = std.HashMapUnmanaged(i32, i64, SameHash, std.hash_map.default_max_load_percentage);
