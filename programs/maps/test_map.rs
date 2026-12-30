use crate::task::{COUNT, new_map};
use std::hash::BuildHasher;

// The functions of map_steps.h.
unsafe extern "C" {
    safe fn step_next() -> i32;
    safe fn step_key() -> i32;
    safe fn step_value() -> i64;
    safe fn step_answer(v: i64);
}

// Does the steps of map_steps.c with the map of the measured program.
pub fn test_map<S: BuildHasher + Default>() {
    let mut map = new_map::<S>(COUNT);
    loop {
        let what = step_next();
        let key = step_key();
        match what {
            0 => return,
            1 => {
                if let Some(&v) = map.get(&key) {
                    step_answer(v);
                }
            }
            2 | 9 => {
                if let Some(v) = map.get_mut(&key) {
                    step_answer(*v);
                    *v = step_value();
                }
            }
            3 | 10 => {
                if let Some(v) = map.remove(&key) {
                    step_answer(v);
                }
            }
            4 => {
                map.insert(key, step_value());
            }
            5 => {
                for v in map.values_mut() {
                    *v = v.wrapping_add(step_value());
                    step_answer(*v);
                }
            }
            6 => step_answer(map.capacity() as i64),
            7 => step_answer(map.hasher().hash_one(key) as i64),
            8 => {} // its marks cannot be read
            _ => panic!("unknown step"),
        }
    }
}
