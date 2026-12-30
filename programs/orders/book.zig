// The book and the handling of messages, for the measured program and for its test.
const std = @import("std");
const messages = @import("messages.zig");
const Message = messages.Message;
const Part = messages.Part;

pub const capacity = @import("options").capacity;

pub const Order = struct { price: i64, amount: i64 };
// The other map of the library, AutoHashMapUnmanaged, gets slower when keys are removed and
// added for long, as its documentation says. This one leaves no traces of removed keys.
const Orders = std.array_hash_map.Auto(i64, Order);

const Wrong = error{ Exists, Full, Unknown, TooLarge, TooMuch };

fn reason(why: Wrong) i64 {
    return switch (why) {
        error.Exists => 1,
        error.Full => 2,
        error.Unknown => 3,
        error.TooLarge => 4,
        error.TooMuch => 5,
    };
}

pub const Book = struct {
    orders: Orders,
    cash: i64 = 0,
    traded: i64 = 0,
    accepted: i64 = 0,

    pub fn init(gpa: std.mem.Allocator) !Book {
        var orders: Orders = .empty;
        try orders.ensureTotalCapacity(gpa, capacity);
        return .{ .orders = orders };
    }

    pub fn deinit(b: *Book, gpa: std.mem.Allocator) void {
        b.orders.deinit(gpa);
    }

    // Fills 1 to 8 parts, or none if one is wrong. The parts take from the orders at once,
    // and a wrong one gives back what those before it took. An order with nothing left is
    // not open any more; it goes when all parts are right, so a wrong message moves nothing.
    fn fill(b: *Book, parts: []const Part) Wrong!i64 {
        var from: [messages.parts_max]*Order = undefined;
        var used_up: [messages.parts_max]i64 = undefined;
        var done: usize = 0;
        var used: usize = 0;
        var cash = b.cash;
        var total: i64 = 0;
        errdefer for (from[0..done], parts[0..done]) |o, p| {
            o.amount += p.amount;
        };
        for (parts) |p| {
            const o = b.orders.getPtr(p.number) orelse return error.Unknown;
            if (o.amount == 0) return error.Unknown;
            const cost = std.math.mul(i64, o.price, p.amount) catch return error.TooLarge;
            cash = std.math.add(i64, cash, cost) catch return error.TooLarge;
            if (p.amount > o.amount) return error.TooMuch;
            o.amount -= p.amount;
            total += p.amount;
            from[done] = o;
            done += 1;
            if (o.amount == 0) {
                used_up[used] = p.number;
                used += 1;
            }
        }
        b.cash = cash;
        b.traded += total;
        for (used_up[0..used]) |number| _ = b.orders.swapRemove(number);
        return total;
    }

    fn change(b: *Book, gpa: std.mem.Allocator, m: Message, parts: []const Part) (Wrong || std.mem.Allocator.Error)!i64 {
        switch (m.kind) {
            .add => {
                if (b.orders.count() == capacity) return if (b.orders.contains(m.number)) error.Exists else error.Full;
                const entry = try b.orders.getOrPut(gpa, m.number);
                if (entry.found_existing) return error.Exists;
                entry.value_ptr.* = .{ .price = m.price, .amount = m.amount };
                return m.amount;
            },
            .fill => return b.fill(&.{.{ .number = m.number, .amount = m.amount }}),
            .cancel => {
                const entry = b.orders.fetchSwapRemove(m.number) orelse return error.Unknown;
                return entry.value.amount;
            },
            .basket => return b.fill(parts[@intCast(m.number)..][0..@intCast(m.amount)]),
            _ => @panic("unknown message"),
        }
    }

    // The answer: 8 times the amount, or the reason why the message is wrong.
    pub fn handle(b: *Book, gpa: std.mem.Allocator, m: Message, parts: []const Part) !i64 {
        const amount = b.change(gpa, m, parts) catch |err| switch (err) {
            error.OutOfMemory => return error.OutOfMemory,
            else => |why| return reason(why),
        };
        b.accepted += 1;
        return amount * 8;
    }
};
