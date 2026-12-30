// The functions of run.h.
unsafe extern "C" {
    pub safe fn bench_bias() -> i64;
    pub safe fn bench_start(number: i64);
    pub safe fn bench_stop() -> i32;
    pub safe fn bench_put_i64(v: i64);
    pub safe fn bench_put_f32(v: f32);
    pub safe fn bench_put_f64(v: f64);
    pub safe fn bench_finish();
}
