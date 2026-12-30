// See programs/guarantees.txt. The functions and types are those of the measured programs.
const std = @import("std");
const hash = @import("hash");
const same = @import("same_hash");

// The functions of guarantee.h.
extern fn guarantee_case() i32;
extern fn guarantee_value() i64;
extern fn guarantee_answer(v: i64) void;
extern fn guarantee_use(p: *const anyopaque) void;

const Item = struct { hp: i64, pos: f64 };
const Tile = enum { floor, wall, nest };
const Order = struct { price: i64, amount: i64 };
// The columns of `particles_columns`.
const Particle = struct { px: f32, py: f32, vx: f32, vy: f32, mass: f32, kind: u8, tag: i64 };
const Row = struct { x: f32, kind: u8, tag: i64 };
const lanes = 8;
const Lanes = @Vector(lanes, f32);
const n = 4;
const many = 20;

/// The map of `maps`, whose room is a u32.
fn filledMap(Map: type, gpa: std.mem.Allocator, v: i64) !i64 {
    var map: Map = .empty;
    try map.ensureTotalCapacity(gpa, @intCast(v));
    guarantee_use(&map);
    if (map.capacity() < v) return -1; // never right
    for (0..@intCast(v)) |k| try map.put(gpa, @intCast(k), 1);
    return @intCast(map.count());
}

fn check(what: i32, v: i64) !i64 {
    const gpa = std.heap.c_allocator;
    const i: usize = @bitCast(v);
    const low: i32 = @truncate(v);
    var fixed: [n]Item = undefined;
    const items = try gpa.alloc(Item, n);
    const longs = try gpa.alloc(i64, n);
    const ints = try gpa.alloc(i32, n);
    const places = try gpa.alloc(usize, n);
    const numbers = try gpa.alloc(i64, many);
    const floats = try gpa.alloc(f32, many);
    var tiles: [240]Tile = undefined;
    var rows: std.MultiArrayList(Row) = try .initCapacity(gpa, n);
    for (0..n) |k| {
        const x: i64 = @intCast(10 * k);
        fixed[k] = .{ .hp = x, .pos = 0 };
        items[k] = fixed[k];
        longs[k] = x;
        places[k] = 10 * k;
        ints[k] = @intCast(x);
        rows.appendAssumeCapacity(.{ .x = @floatFromInt(x), .kind = @intCast(x), .tag = x });
    }
    for (0..many) |k| {
        numbers[k] = @intCast(k);
        floats[k] = @floatFromInt(k);
    }
    for (&tiles, 0..) |*tile, k| tile.* = @enumFromInt(k % 3);
    var sum: i64 = 0;
    switch (what) {
        1 => return @as(i64, if (v < 0) std.math.minInt(i64) + 5 else std.math.maxInt(i64) - 5) + v,
        2 => return @as(i64, if (v < 0) std.math.maxInt(i64) - 5 else std.math.minInt(i64) + 5) - v,
        3 => return v * 4294967296,
        4 => return @as(i32, if (v < 0) std.math.minInt(i32) + 5 else std.math.maxInt(i32) - 5) + low,
        5 => return @as(i32, if (v < 0) std.math.maxInt(i32) - 5 else std.math.minInt(i32) + 5) - low,
        6 => return -low,
        7 => return @as(u32, @truncate(i)) + 1,
        8 => return @as(u32, @intCast(v)),
        9 => return @as(i32, @intCast(v)),
        10 => return @as(u8, @intCast(v)),
        12 => return @bitCast(@as(usize, std.math.maxInt(usize) - 5) + i),
        13 => return @bitCast(@as(usize, 5) - i),
        14 => return @bitCast(i * 4294967296),
        15 => return @bitCast(@as(usize, @intCast(v))),
        20 => {
            fixed[i].hp += 1;
            return fixed[i].hp;
        },
        21 => {
            longs[i] += 1;
            return longs[i];
        },
        22 => {
            ints[i] += 1;
            return ints[i];
        },
        23 => {
            items[i].hp += 1;
            return items[i].hp;
        },
        24 => {
            const xs = rows.items(.x);
            xs[i] += 1;
            return @trunc(xs[i]);
        },
        25 => {
            const kinds = rows.items(.kind);
            kinds[i] += 1;
            return kinds[i];
        },
        26 => {
            const tags = rows.items(.tag);
            tags[i] += 1;
            return tags[i];
        },
        27 => return @intFromEnum(tiles[i]),
        29 => {
            const eight: Lanes = floats[i..][0..lanes].*;
            return @trunc(@reduce(.Add, eight));
        },
        30 => {
            floats[i..][0..lanes].* = @as(Lanes, @splat(100));
            var all: f32 = 0;
            for (floats) |x| all += x;
            return @trunc(all);
        },
        31 => {
            for (numbers[i..][0..8]) |x| sum += x;
            return sum;
        },
        32 => {
            for (numbers[12..][0..i]) |x| sum += x;
            return sum;
        },
        33 => {
            for (longs[i .. i +% 2]) |x| sum += x;
            return sum;
        },
        36 => {
            places[i] += 1;
            return @intCast(places[i]);
        },
        40 => {
            const list = try gpa.alloc(i64, i);
            guarantee_use(list.ptr);
            list[i - 1] = v;
            return list[i - 1];
        },
        51 => {
            var map: std.array_hash_map.Auto(i64, Order) = .empty; // of `orders`
            try map.ensureTotalCapacity(gpa, i);
            guarantee_use(&map);
            if (map.capacity() < i) return -1; // never right
            for (0..i) |k| try map.put(gpa, @intCast(k), .{ .price = 1, .amount = 1 });
            return @intCast(map.count());
        },
        49 => return filledMap(hash.Map, gpa, v),
        52 => return filledMap(same.Map, gpa, v),
        39, 53 => {
            var columns: std.MultiArrayList(Particle) = try .initCapacity(gpa, n);
            const added = if (what == 39) n else i;
            for (0..added) |k| columns.appendAssumeCapacity(.{ .px = 0, .py = 0, .vx = 0, .vy = 0, .mass = 0, .kind = 0, .tag = @intCast(10 * k) });
            if (what == 39) return columns.slice().get(i).tag;
            return @intCast(columns.len);
        },
        44, 46 => {
            var list: std.ArrayList(Item) = try .initCapacity(gpa, if (what == 44) i else n);
            guarantee_use(list.items.ptr);
            for (0..i) |_| list.appendAssumeCapacity(.{ .hp = 1, .pos = 0 });
            return @intCast(list.items.len);
        },
        45 => {
            var columns: std.MultiArrayList(Row) = try .initCapacity(gpa, i);
            guarantee_use(&columns);
            for (0..i) |_| columns.appendAssumeCapacity(.{ .x = 1, .kind = 1, .tag = 1 });
            return @intCast(columns.len);
        },
        else => std.process.exit(3),
    }
}

pub fn main() !void {
    const what = guarantee_case();
    guarantee_answer(try check(what, guarantee_value()));
}
