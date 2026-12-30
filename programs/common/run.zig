// The functions of run.h.
pub extern fn bench_bias() i64;
pub extern fn bench_start(number: i64) void;
pub extern fn bench_stop() i32;
pub extern fn bench_put_i64(v: i64) void;
pub extern fn bench_put_f32(v: f32) void;
pub extern fn bench_put_f64(v: f64) void;
pub extern fn bench_finish() void;
