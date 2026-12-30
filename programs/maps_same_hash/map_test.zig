const test_map = @import("test_map");
const hash = @import("hash.zig");

pub fn main() !void {
    try test_map.play(hash.Map, hash.SameHash);
}
