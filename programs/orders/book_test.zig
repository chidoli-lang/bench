const std = @import("std");
const books = @import("book.zig");
const messages = @import("messages.zig");

// The functions of book_steps.h.
extern fn step_next() i32;
extern fn step_book() i32;
extern fn step_message(m: *messages.Message, parts: *messages.Parts) void;
extern fn step_number() i64;
extern fn step_answer(v: i64) void;
extern fn step_sums(accepted: i64, cash: i64, traded: i64, open: i64) void;
extern fn step_order(number: i64, price: i64, amount: i64) void;

// Does the steps of book_steps.c with two books of the measured program.
pub fn main() !void {
    const gpa = std.heap.c_allocator;
    var both = [_]books.Book{ try .init(gpa), try .init(gpa) };
    defer for (&both) |*b| b.deinit(gpa);
    var parts: messages.Parts = undefined;
    while (true) {
        const what = step_next();
        const b = &both[@intCast(step_book())];
        switch (what) {
            0 => return,
            1 => {
                var m: messages.Message = undefined;
                step_message(&m, &parts);
                step_answer(try b.handle(gpa, m, &parts));
            },
            2 => {
                step_sums(b.accepted, b.cash, b.traded, @intCast(b.orders.count()));
                for (b.orders.keys(), b.orders.values()) |number, o| step_order(number, o.price, o.amount);
            },
            3 => {
                const number = step_number();
                if (b.orders.get(number)) |o| step_order(number, o.price, o.amount);
            },
            else => return error.UnknownStep,
        }
    }
}
