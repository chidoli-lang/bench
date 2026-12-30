// The task of `maps`, for the map of the standard library with any hash function.
#[path = "../common/run.rs"]
mod run;
use run::*;
use std::collections::HashMap;
use std::hash::BuildHasher;

pub const COUNT: usize = 100_000;
const BATCH: usize = COUNT / 10;
const FRAMES: usize = 1050;

pub type Map<S> = HashMap<i32, i64, S>;

pub fn new_map<S: BuildHasher + Default>(room: usize) -> Map<S> {
    HashMap::with_capacity_and_hasher(room, S::default())
}

fn key_of(i: i64) -> i32 {
    let mut x = u32::try_from(i).expect("integer overflow");
    x = x.wrapping_mul(0x9E3779B1);
    x ^= x >> 15;
    x = x.wrapping_mul(0x85EBCA77);
    x ^= x >> 13;
    x as i32
}

struct World<S> {
    map: Map<S>,
    lookup: Vec<i32>,
    live: Vec<i32>,
    turn: Vec<usize>,
}

#[derive(Clone, Copy, Default)]
struct Results {
    looked: i64,
    found: i64,
    replaced: i64,
    removed: i64,
    sum: i64,
}

fn shuffle<T>(list: &mut [T], rng: &mut i64) {
    for s in (1..list.len()).rev() {
        *rng = (*rng * 1103515245 + 12345) % 2147483647;
        list.swap(s, (*rng % (s as i64 + 1)) as usize);
    }
}

fn first_state<S: BuildHasher + Default>(bias: i64) -> World<S> {
    let mut map = new_map(COUNT);
    let mut live = Vec::with_capacity(COUNT);
    let mut lookup = Vec::with_capacity(COUNT);
    for i in 0..COUNT as i64 {
        let key = key_of(i + bias);
        map.insert(key, i * 17 % 1000 + 1 + bias);
        live.push(key);
        lookup.push(if i % 4 == 0 {
            key_of(COUNT as i64 + i + bias)
        } else {
            key
        });
    }
    let mut turn: Vec<usize> = (0..BATCH).collect();
    let mut rng = 123456789 + bias;
    shuffle(&mut lookup, &mut rng);
    shuffle(&mut live, &mut rng);
    shuffle(&mut turn, &mut rng);
    World {
        map,
        lookup,
        live,
        turn,
    }
}

fn step<S: BuildHasher>(w: &mut World<S>, n: usize) -> Results {
    let offset = n * BATCH % COUNT;
    let mut r = Results::default();
    for key in &w.lookup {
        let v = match w.map.get(key) {
            Some(&v) => {
                r.found += 1;
                v
            }
            None => n as i64,
        };
        r.looked = r.looked.wrapping_mul(31).wrapping_add(v);
    }

    for k in 0..BATCH {
        let q = w.live[(offset + BATCH + k) % COUNT];
        if let Some(v) = w.map.get_mut(&q) {
            r.replaced = r.replaced.wrapping_add(*v);
            *v = (q as i64).wrapping_mul(7).wrapping_add((n + k) as i64);
        }
    }

    for k in 0..BATCH {
        if let Some(v) = w.map.remove(&w.live[(offset + k) % COUNT]) {
            r.removed = r.removed.wrapping_add(v);
        }
    }

    for (k, turn) in w.turn.iter().enumerate() {
        let q = w.live[(offset + turn) % COUNT];
        let v = (q as i64).wrapping_mul(3).wrapping_add((n + k) as i64);
        w.map.insert(q, r.removed.wrapping_add(v));
    }

    let delta = (n % 5) as i64 - 2;
    for v in w.map.values_mut() {
        *v = v.wrapping_add(delta);
        r.sum = r.sum.wrapping_add(*v);
    }
    r
}

fn put_state<S: BuildHasher>(w: &World<S>) {
    for key in &w.live {
        if let Some(&v) = w.map.get(key) {
            bench_put_i64(v);
        }
    }
}

pub fn run<S: BuildHasher + Default>() {
    let mut w = first_state::<S>(bench_bias());
    let mut results = [Results::default(); FRAMES];
    for frame in 0..FRAMES {
        bench_start(frame as i64);
        results[frame] = step(&mut w, frame);
        let due = bench_stop() as usize;
        if due != 0 {
            for r in &results[frame + 1 - due..=frame] {
                for v in [r.looked, r.found, r.replaced, r.removed, r.sum] {
                    bench_put_i64(v);
                }
            }
            put_state(&w);
        }
    }
    bench_finish();
}
