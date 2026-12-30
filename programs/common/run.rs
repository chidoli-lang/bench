// The functions of run.h.
unsafe extern "C" {
    pub safe fn bench_bias() -> i64;
    pub safe fn bench_clock() -> i64;
    pub safe fn bench_frame(number: i64, time: i64) -> i32;
    pub safe fn bench_put_i64(v: i64);
    pub safe fn bench_put_f32(v: f32);
    pub safe fn bench_end();
}
