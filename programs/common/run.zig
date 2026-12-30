// The functions of run.h.
pub extern fn bench_bias() i64;
pub extern fn bench_clock() i64;
pub extern fn bench_frame(number: i64, time: i64) i32;
pub extern fn bench_put_i64(v: i64) void;
pub extern fn bench_put_f32(v: f32) void;
pub extern fn bench_end() void;
