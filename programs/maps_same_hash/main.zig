const task = @import("task");
const hash = @import("hash.zig");

pub fn main() !void {
    try task.play(hash.Map);
}
