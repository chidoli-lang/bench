mod lanes;
#[path = "../common/run.rs"]
mod run;
use lanes::*;
use run::*;

const COUNT: usize = 500_003;
const FRAMES: i64 = 1050;
const DT: f32 = 0.016;

struct Post {
    x: f32,
    y: f32,
    r: f32,
}

const POSTS: [Post; 2] = [
    Post {
        x: 4.0,
        y: 2.0,
        r: 3.0,
    },
    Post {
        x: 12.0,
        y: 6.0,
        r: 4.0,
    },
];

struct Particles {
    x: Vec<f32>,
    y: Vec<f32>,
    vx: Vec<f32>,
    vy: Vec<f32>,
}

fn draw(rng: &mut i64, m: i64) -> f32 {
    *rng = (*rng * 1103515245 + 12345) % 2147483647;
    (*rng % m) as f32 * 0.0009765625
}

fn first_state(bias: i64) -> Particles {
    let mut ps = Particles {
        x: Vec::with_capacity(COUNT),
        y: Vec::with_capacity(COUNT),
        vx: Vec::with_capacity(COUNT),
        vy: Vec::with_capacity(COUNT),
    };
    let mut rng = 246813579 + bias;
    for _ in 0..COUNT {
        ps.x.push(draw(&mut rng, 16384));
        ps.y.push(draw(&mut rng, 8192));
        ps.vx.push(draw(&mut rng, 4096) + 0.25);
        ps.vy.push(draw(&mut rng, 1024) + 0.25);
    }
    ps
}

fn touches(post: &Post, x: f32, y: f32) -> bool {
    let (dx, dy) = (x - post.x, y - post.y);
    dx * dx + dy * dy < post.r * post.r
}

fn touches_lanes(post: &Post, x: Lanes, y: Lanes) -> Mask {
    let dx = x.sub(Lanes::filled(post.x));
    let dy = y.sub(Lanes::filled(post.y));
    dx.mul(dx)
        .add(dy.mul(dy))
        .less(Lanes::filled(post.r * post.r))
}

fn step(ps: &mut Particles) {
    let (xs, last_x) = ps.x.as_chunks_mut::<LANES>();
    let (ys, last_y) = ps.y.as_chunks_mut::<LANES>();
    let (vxs, last_vx) = ps.vx.as_chunks_mut::<LANES>();
    let (vys, last_vy) = ps.vy.as_chunks_mut::<LANES>();
    let dt = Lanes::filled(DT);
    for (((px, py), pvx), pvy) in xs.iter_mut().zip(ys).zip(vxs).zip(vys) {
        let (vx, vy) = (Lanes::load(pvx), Lanes::load(pvy));
        let x = Lanes::load(px).add(vx.mul(dt));
        let y = Lanes::load(py).add(vy.mul(dt));
        let mut hit = Mask::none();
        for post in &POSTS {
            hit = hit.or(touches_lanes(post, x, y));
        }
        x.store(px);
        y.store(py);
        vx.negated_where(hit).store(pvx);
        vy.negated_where(hit).store(pvy);
    }
    for (((x, y), vx), vy) in last_x.iter_mut().zip(last_y).zip(last_vx).zip(last_vy) {
        *x += *vx * DT;
        *y += *vy * DT;
        let mut hit = false;
        for post in &POSTS {
            hit |= touches(post, *x, *y);
        }
        if hit {
            *vx = -*vx;
            *vy = -*vy;
        }
    }
}

fn put_state(ps: &Particles) {
    for i in 0..ps.x.len() {
        bench_put_f32(ps.x[i]);
        bench_put_f32(ps.y[i]);
        bench_put_f32(ps.vx[i]);
        bench_put_f32(ps.vy[i]);
    }
}

fn main() {
    let mut ps = first_state(bench_bias());
    for frame in 0..FRAMES {
        bench_start(frame);
        step(&mut ps);
        if bench_stop() != 0 {
            put_state(&ps);
        }
    }
    bench_finish();
}
