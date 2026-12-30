const std = @import("std");
const run = @import("run");
const books = @import("book.zig");
const messages = @import("messages.zig");

const frames = 1050;

const Results = struct { answers: u64, accepted: i64, cash: i64, traded: i64, open: i64 };

fn step(b: *books.Book, gpa: std.mem.Allocator, list: []const messages.Message, parts: []const messages.Part) !Results {
    var answers: u64 = 0;
    for (list) |m| answers = answers *% 31 +% @as(u64, @bitCast(try b.handle(gpa, m, parts)));
    return .{
        .answers = answers,
        .accepted = b.accepted,
        .cash = b.cash,
        .traded = b.traded,
        .open = @intCast(b.orders.count()),
    };
}

fn putState(b: *const books.Book, source: *const messages.Source) !void {
    if (source.count() != b.orders.count()) return error.OtherOrders;
    for (0..b.orders.count()) |i| {
        const number = source.number(@intCast(i));
        const o = b.orders.get(number) orelse return error.OrderMissing;
        for ([_]i64{ number, o.price, o.amount }) |v| run.bench_put_i64(v);
    }
}

pub fn main() !void {
    const gpa = std.heap.c_allocator;
    var book: books.Book = try .init(gpa);
    defer book.deinit(gpa);
    const source = messages.Source.open(books.capacity, run.bench_bias()) orelse return error.NoMessages;
    defer source.close();
    var list: messages.Messages = undefined;
    var parts: messages.Parts = undefined;
    var results: [frames]Results = undefined;
    for (0..frames) |frame| {
        source.frame(&list, &parts);
        run.bench_start(@intCast(frame));
        results[frame] = try step(&book, gpa, &list, &parts);
        const due: usize = @intCast(run.bench_stop());
        if (due == 0) continue;
        for (results[frame + 1 - due .. frame + 1]) |r| {
            for ([_]i64{ @bitCast(r.answers), r.accepted, r.cash, r.traded, r.open }) |v| run.bench_put_i64(v);
        }
        try putState(&book, source);
    }
    run.bench_finish();
}
