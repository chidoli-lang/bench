// The task of `maps`, for the map of the standard library with any hash function.
const std = @import("std");
const run = @import("run");

const count = 100_000;
const batch = count / 10;
const frames = 1050;

const Results = struct { looked: i64 = 0, found: i64 = 0, replaced: i64 = 0, removed: i64 = 0, sum: i64 = 0 };

fn keyOf(i: i64) i32 {
    var x: u32 = @intCast(i);
    x *%= 0x9E3779B1;
    x ^= x >> 15;
    x *%= 0x85EBCA77;
    x ^= x >> 13;
    return @bitCast(x);
}

fn shuffle(T: type, list: []T, rng: *i64) void {
    var s = list.len - 1;
    while (s > 0) : (s -= 1) {
        rng.* = @rem(rng.* * 1103515245 + 12345, 2147483647);
        const j: usize = @intCast(@rem(rng.*, @as(i64, @intCast(s)) + 1));
        std.mem.swap(T, &list[s], &list[j]);
    }
}

pub fn newMap(Map: type, gpa: std.mem.Allocator) !Map {
    var map: Map = .empty;
    try map.ensureTotalCapacity(gpa, count);
    return map;
}

fn World(Map: type) type {
    return struct {
        map: Map,
        lookup: []i32,
        live: []i32,
        turn: []usize,

        const Self = @This();

        fn first(gpa: std.mem.Allocator, bias: i64) !Self {
            var w: Self = .{
                .map = try newMap(Map, gpa),
                .lookup = try gpa.alloc(i32, count),
                .live = try gpa.alloc(i32, count),
                .turn = try gpa.alloc(usize, batch),
            };
            for (w.live, w.lookup, 0..) |*live, *lookup, n| {
                const i: i64 = @intCast(n);
                const key = keyOf(i + bias);
                try w.map.put(gpa, key, @rem(i * 17, 1000) + 1 + bias);
                live.* = key;
                lookup.* = if (n % 4 == 0) keyOf(count + i + bias) else key;
            }
            for (w.turn, 0..) |*turn, k| turn.* = k;
            var rng = 123456789 + bias;
            shuffle(i32, w.lookup, &rng);
            shuffle(i32, w.live, &rng);
            shuffle(usize, w.turn, &rng);
            return w;
        }

        fn deinit(w: *Self, gpa: std.mem.Allocator) void {
            w.map.deinit(gpa);
            gpa.free(w.lookup);
            gpa.free(w.live);
            gpa.free(w.turn);
        }

        fn step(w: *Self, gpa: std.mem.Allocator, n: usize) !Results {
            const offset = n * batch % count;
            var r: Results = .{};
            for (w.lookup) |key| {
                var v: i64 = @intCast(n);
                if (w.map.get(key)) |value| {
                    v = value;
                    r.found += 1;
                }
                r.looked = r.looked *% 31 +% v;
            }

            for (0..batch) |k| {
                const q = w.live[(offset + batch + k) % count];
                if (w.map.getPtr(q)) |value| {
                    r.replaced +%= value.*;
                    value.* = @as(i64, q) *% 7 +% @as(i64, @intCast(n + k));
                }
            }

            for (0..batch) |k| {
                if (w.map.fetchRemove(w.live[(offset + k) % count])) |entry| r.removed +%= entry.value;
            }

            for (w.turn, 0..) |turn, k| {
                const q = w.live[(offset + turn) % count];
                try w.map.put(gpa, q, r.removed +% (@as(i64, q) *% 3 +% @as(i64, @intCast(n + k))));
            }

            const delta = @as(i64, @intCast(n % 5)) - 2;
            var values = w.map.valueIterator();
            while (values.next()) |value| {
                value.* +%= delta;
                r.sum +%= value.*;
            }
            return r;
        }

        fn putState(w: *const Self) void {
            for (w.live) |key| {
                if (w.map.get(key)) |value| run.bench_put_i64(value);
            }
        }
    };
}

pub fn play(Map: type) !void {
    const gpa = std.heap.c_allocator;
    var w: World(Map) = try .first(gpa, run.bench_bias());
    defer w.deinit(gpa);
    var results: [frames]Results = undefined;
    for (0..frames) |frame| {
        run.bench_start(@intCast(frame));
        results[frame] = try w.step(gpa, frame);
        const due: usize = @intCast(run.bench_stop());
        if (due == 0) continue;
        for (results[frame + 1 - due .. frame + 1]) |r| {
            for ([_]i64{ r.looked, r.found, r.replaced, r.removed, r.sum }) |v| run.bench_put_i64(v);
        }
        w.putState();
    }
    run.bench_finish();
}
