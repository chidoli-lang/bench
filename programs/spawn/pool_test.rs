mod pool;
use pool::{Handle, Pool};

// The functions of pool_steps.h.
unsafe extern "C" {
    safe fn step_next() -> i32;
    safe fn step_handle() -> i64;
    safe fn step_value() -> i64;
    safe fn step_object(hp: i64, x: f32);
}

#[derive(Clone, Copy)]
#[allow(dead_code)]
struct Entity {
    x: f32,
    y: f32,
    vx: f32,
    vy: f32,
    hp: i64,
}

fn main() {
    let mut pool = Pool::with_room(160_000);
    let mut handles = vec![Handle::default(); 900_000];
    loop {
        match step_next() {
            0 => return,
            1 => {
                let v = step_value();
                handles[step_handle() as usize] = pool.insert(Entity {
                    x: (v % 4096) as f32,
                    y: 0.0,
                    vx: 0.0,
                    vy: 0.0,
                    hp: v,
                });
            }
            2 => {
                if let Some(e) = pool.get(handles[step_handle() as usize]) {
                    step_object(e.hp, e.x);
                }
            }
            3 => {
                if let Some(e) = pool.remove(handles[step_handle() as usize]) {
                    step_object(e.hp, e.x);
                }
            }
            _ => {
                for e in pool.iter_mut() {
                    step_object(e.hp, e.x);
                }
            }
        }
    }
}
