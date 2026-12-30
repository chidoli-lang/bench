#[path = "../common/run.rs"]
mod run;
use run::*;

const COUNT: usize = 1_000_000;
const FRAMES: i64 = 1050;
const DT: f32 = 0.016;

struct Particles {
    px: Vec<f32>,
    py: Vec<f32>,
    vx: Vec<f32>,
    vy: Vec<f32>,
    mass: Vec<f32>,
    kind: Vec<u8>,
    tag: Vec<i64>,
}

fn first_state(bias: i64) -> Particles {
    let mut ps = Particles {
        px: Vec::with_capacity(COUNT),
        py: Vec::with_capacity(COUNT),
        vx: Vec::with_capacity(COUNT),
        vy: Vec::with_capacity(COUNT),
        mass: Vec::with_capacity(COUNT),
        kind: Vec::with_capacity(COUNT),
        tag: Vec::with_capacity(COUNT),
    };
    for i in 0..COUNT as i64 {
        ps.px.push((i + bias) as f32 * 0.25);
        ps.py.push((i + bias) as f32 * 0.125);
        ps.vx.push((i % 1024 + bias) as f32 * 0.5 + 0.1);
        ps.vy.push((i % 512 + bias) as f32 * 0.25 + 1.0);
        ps.mass.push(1.0);
        ps.kind.push((i % 4) as u8);
        ps.tag.push(i);
    }
    ps
}

fn step(ps: &mut Particles) {
    for (px, vx) in ps.px.iter_mut().zip(&ps.vx) {
        *px += vx * DT;
    }
    for (py, vy) in ps.py.iter_mut().zip(&ps.vy) {
        *py += vy * DT;
    }
}

fn put_state(ps: &Particles) {
    for i in 0..ps.px.len() {
        bench_put_f32(ps.px[i]);
        bench_put_f32(ps.py[i]);
        bench_put_f32(ps.vx[i]);
        bench_put_f32(ps.vy[i]);
        bench_put_f32(ps.mass[i]);
        bench_put_i64(ps.kind[i] as i64);
        bench_put_i64(ps.tag[i]);
    }
}

fn main() {
    let mut ps = first_state(bench_bias());
    for frame in 0..FRAMES {
        let start = bench_clock();
        step(&mut ps);
        let end = bench_clock();
        if bench_frame(frame, end - start) != 0 {
            put_state(&ps);
        }
    }
    bench_end();
}
