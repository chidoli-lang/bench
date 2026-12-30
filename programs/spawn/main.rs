mod pool;
#[path = "../common/run.rs"]
mod run;
use pool::{Handle, Pool};
use run::*;

const COUNT: usize = 160_000;
const BATCH: usize = COUNT / 4;
const FRAMES: usize = 1050;
const DT: f32 = 0.016;

#[derive(Clone, Copy)]
struct Entity {
    x: f32,
    y: f32,
    vx: f32,
    vy: f32,
    hp: i64,
}

#[derive(Clone, Copy, Default)]
struct Removed {
    hp: i64,
    pos: f64,
}

struct World {
    pool: Pool<Entity>,
    handles: Vec<Handle>,
    order: Vec<usize>,
    turn: Vec<usize>,
}

fn shuffle(list: &mut [usize], rng: &mut i64) {
    for s in (1..list.len()).rev() {
        *rng = (*rng * 1103515245 + 12345) % 2147483647;
        list.swap(s, (*rng % (s as i64 + 1)) as usize);
    }
}

fn first_state(bias: i64) -> World {
    let mut pool = Pool::with_room(COUNT as u32);
    let mut handles = Vec::with_capacity(COUNT);
    for i in 0..COUNT as i64 {
        let f = ((i * 13) % 1000 + 1 + bias) as f32 * 0.04;
        handles.push(pool.insert(Entity {
            x: f,
            y: f * 0.5,
            vx: (i % 9 - 4 + bias) as f32 * 0.1,
            vy: (i % 7 - 3 + bias) as f32 * 0.1,
            hp: i % 50 + 10 + bias,
        }));
    }
    let mut order: Vec<usize> = (0..COUNT).collect();
    let mut turn: Vec<usize> = (0..BATCH).collect();
    let mut rng = 987654321 + bias;
    shuffle(&mut order, &mut rng);
    shuffle(&mut turn, &mut rng);
    World {
        pool,
        handles,
        order,
        turn,
    }
}

fn step(w: &mut World, n: usize) -> Removed {
    let offset = n * BATCH % COUNT;
    let mut removed = Removed::default();
    for k in 0..BATCH {
        let i = w.order[(offset + k) % COUNT];
        if let Some(e) = w.pool.remove(w.handles[i]) {
            removed.hp += e.hp;
            removed.pos += (e.x + e.y) as f64;
        }
    }

    let base = removed.hp % 100 + 10;
    for (k, turn) in w.turn.iter().enumerate() {
        let i = w.order[(offset + turn) % COUNT];
        let f = ((i + n) % 1000) as f32 * 0.05;
        w.handles[i] = w.pool.insert(Entity {
            x: f,
            y: f * 0.5,
            vx: 0.25,
            vy: -0.125,
            hp: base + (k % 17) as i64,
        });
    }

    for e in w.pool.iter_mut() {
        e.x += e.vx * DT;
        e.y += e.vy * DT;
        e.hp += 1;
    }
    removed
}

fn put_state(w: &mut World) {
    for &h in &w.handles {
        if let Some(e) = w.pool.get(h) {
            bench_put_f32(e.x);
            bench_put_f32(e.y);
            bench_put_f32(e.vx);
            bench_put_f32(e.vy);
            bench_put_i64(e.hp);
        }
    }
}

fn main() {
    let mut w = first_state(bench_bias());
    let mut results = [Removed::default(); FRAMES];
    for frame in 0..FRAMES {
        bench_start(frame as i64);
        results[frame] = step(&mut w, frame);
        let due = bench_stop() as usize;
        if due != 0 {
            for r in &results[frame + 1 - due..=frame] {
                bench_put_i64(r.hp);
                bench_put_f64(r.pos);
            }
            put_state(&mut w);
        }
    }
    bench_finish();
}
