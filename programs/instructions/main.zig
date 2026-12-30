// See programs/instructions.sh. The same in each language.
extern fn guarantee_case() i32;
extern fn guarantee_value() i64;
extern fn guarantee_answer(v: i64) void;

const count = 1000;

// Each has code of its own, which programs/instructions.sh reads.
noinline fn advance(xs: []f32, vs: []const f32) void {
    for (xs, vs) |*x, v| x.* += v * 0.25;
}

noinline fn back(xs: []f32, vs: []const f32) void {
    var i: usize = 0;
    while (i + 8 <= xs.len) : (i += 8) {
        const x: @Vector(8, f32) = xs[i..][0..8].*;
        const v: @Vector(8, f32) = vs[i..][0..8].*;
        xs[i..][0..8].* = x - v;
    }
}

noinline fn larger(ps: []u32, qs: []const u32) void {
    for (ps, qs) |*p, q| p.* = @max(p.*, q);
}

// Zig 0.17 leaves loops as they are, see programs/README.md. So this one, which shows on the Mac
// whether the compiler knows the processor, does eight at once.
noinline fn mix(ps: []u32, qs: []const u32, rs: []const u32) void {
    var i: usize = 0;
    while (i + 8 <= ps.len) : (i += 8) {
        const p: @Vector(8, u32) = ps[i..][0..8].*;
        const q: @Vector(8, u32) = qs[i..][0..8].*;
        const r: @Vector(8, u32) = rs[i..][0..8].*;
        ps[i..][0..8].* = p ^ q ^ r;
    }
    while (i < ps.len) : (i += 1) ps[i] = ps[i] ^ qs[i] ^ rs[i];
}

noinline fn chain(ys: []const u64, first: u64) u64 {
    var h = first;
    for (ys) |y| h = (h >> @intCast(y & 63)) ^ (y & ~h);
    return h;
}

var places: [count]f32 = undefined;
var speeds: [count]f32 = undefined;
var firsts: [count]u32 = undefined;
var seconds: [count]u32 = undefined;
var thirds: [count]u32 = undefined;
var numbers: [count]u64 = undefined;

pub fn main() void {
    const from = guarantee_value();
    for (0..count) |k| {
        const i: i64 = @intCast(k);
        places[k] = @floatFromInt(i + from);
        speeds[k] = @floatFromInt(@rem(i, 7));
        firsts[k] = @intCast(@rem(i * 37 + from, 1000));
        seconds[k] = @intCast(@rem(i * 91, 1000));
        thirds[k] = @intCast(i + from);
        numbers[k] = @as(u64, @intCast(i + from)) * 1234567890123;
    }
    const n: usize = @intCast(guarantee_case());
    advance(places[0..n], speeds[0..n]);
    back(places[0..n], speeds[0..n]);
    larger(firsts[0..n], seconds[0..n]);
    var sum: i64 = 0;
    for (places, firsts) |a, b| sum += @as(i64, @intFromFloat(a * 4)) + b;
    guarantee_answer(sum);
    mix(firsts[0..n], seconds[0..n], thirds[0..n]);
    sum = 0;
    for (firsts) |a| sum += a;
    guarantee_answer(sum);
    guarantee_answer(@intCast(chain(numbers[0..n], 1) >> 1));
}
