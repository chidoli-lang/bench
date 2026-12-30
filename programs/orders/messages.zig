// The functions of shared/orders_messages.h.
pub const messages = 1000;
pub const parts_max = 8;

pub const Kind = enum(i64) { add, fill, cancel, basket, _ };
pub const Message = extern struct { kind: Kind, number: i64, price: i64, amount: i64 };
pub const Part = extern struct { number: i64, amount: i64 };
pub const Messages = [messages]Message;
pub const Parts = [messages * parts_max]Part;

pub const Source = opaque {
    pub const open = orders_open;
    pub const frame = orders_frame;
    pub const count = orders_count;
    pub const number = orders_number;
    pub const close = orders_close;
};
extern fn orders_open(capacity: i64, bias: i64) ?*Source;
extern fn orders_frame(source: *Source, list: *Messages, parts: *Parts) void;
extern fn orders_count(source: *const Source) i64;
extern fn orders_number(source: *const Source, i: i64) i64;
extern fn orders_close(source: *Source) void;
