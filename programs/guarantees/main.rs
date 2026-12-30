// See programs/guarantees.txt. The functions and types are those of the measured programs.
use std::collections::HashMap;
use std::hash::{BuildHasher, Hash};

#[allow(dead_code)]
#[path = "../orders/book.rs"]
mod book;
#[allow(dead_code)]
#[path = "../maps_same_hash/hash.rs"]
mod hash;
#[allow(dead_code)]
#[path = "../orders/messages.rs"]
mod messages;
#[allow(dead_code)]
#[path = "../maps/task.rs"]
mod task;

// The functions of guarantee.h.
unsafe extern "C" {
    safe fn guarantee_case() -> i32;
    safe fn guarantee_value() -> i64;
    safe fn guarantee_answer(v: i64);
    safe fn guarantee_use(p: *const std::ffi::c_void);
}

#[derive(Clone, Copy)]
struct Item {
    hp: i64,
}

#[derive(Clone, Copy)]
enum Tile {
    Floor,
    Wall,
    Nest,
}

const N: usize = 4;
const LESS_ROOM: i64 = -1; // an answer that is never right

// Whether the map has the room that was asked for, and how many keys there are after adding as
// many. Adding makes room when there is too little, so it is asked for before.
fn filled<K: Eq + Hash, V, S: BuildHasher>(
    mut map: HashMap<K, V, S>,
    v: i64,
    entry: fn(i64) -> (K, V),
) -> i64 {
    guarantee_use((&raw const map).cast());
    if map.capacity() < v as usize {
        return LESS_ROOM;
    }
    map.extend((0..v).map(entry));
    map.len() as i64
}

fn check(what: i32, v: i64) -> i64 {
    let mut fixed = [Item { hp: 0 }; N];
    let mut items: Vec<Item> = (0..N as i64).map(|i| Item { hp: 10 * i }).collect();
    fixed.copy_from_slice(&items);
    let mut longs: Vec<i64> = (0..N as i64).map(|i| 10 * i).collect();
    let mut places: Vec<usize> = (0..N).map(|i| 10 * i).collect();
    let mut ints: Vec<i32> = (0..N as i32).map(|i| 10 * i).collect();
    let mut floats: Vec<f32> = longs.iter().map(|&x| x as f32).collect();
    let mut bytes: Vec<u8> = longs.iter().map(|&x| x as u8).collect();
    let many: Vec<i64> = (0..20).collect();
    let mut tiles = [Tile::Floor; 240];
    for (i, tile) in tiles.iter_mut().enumerate() {
        *tile = [Tile::Floor, Tile::Wall, Tile::Nest][i % 3];
    }
    let i = v as usize;
    match what {
        1 => (if v < 0 { i64::MIN + 5 } else { i64::MAX - 5 }) + v,
        2 => (if v < 0 { i64::MAX - 5 } else { i64::MIN + 5 }) - v,
        3 => v * 4294967296,
        4 => ((if v < 0 { i32::MIN + 5 } else { i32::MAX - 5 }) + v as i32) as i64,
        5 => ((if v < 0 { i32::MAX - 5 } else { i32::MIN + 5 }) - v as i32) as i64,
        6 => (-(v as i32)) as i64,
        7 => (v as u32 + 1) as i64,
        8 => u32::try_from(v).expect("integer overflow") as i64,
        12 => (usize::MAX - 5 + i) as i64,
        13 => (5 - i) as i64,
        14 => (i * 4294967296) as i64,
        20 => {
            fixed[i].hp += 1;
            fixed[i].hp
        }
        21 => {
            longs[i] += 1;
            longs[i]
        }
        22 => {
            ints[i] += 1;
            ints[i] as i64
        }
        23 => {
            items[i].hp += 1;
            items[i].hp
        }
        24 => {
            floats[i] += 1.0;
            floats[i] as i64
        }
        25 => {
            bytes[i] += 1;
            bytes[i] as i64
        }
        27 => tiles[i] as i64,
        31 => many[i..][..8].iter().sum(),
        32 => many[12..][..i].iter().sum(),
        33 => longs[i..=i.wrapping_add(1)].iter().sum(),
        36 => {
            places[i] += 1;
            places[i] as i64
        }
        37 => {
            places.swap(i, 0);
            places[0] as i64
        }
        38 => {
            places.swap(0, i);
            places[0] as i64
        }
        40 => {
            let mut list: Vec<i64> = Vec::with_capacity(i);
            guarantee_use(list.as_ptr().cast());
            if list.capacity() < i {
                return LESS_ROOM;
            }
            list.extend(0..v);
            list.len() as i64
        }
        42 => filled(task::new_map::<std::hash::RandomState>(i), v, |k| {
            (k as i32, k)
        }),
        50 => filled(task::new_map::<hash::ChosenHash>(i), v, |k| (k as i32, k)),
        51 => filled(book::Book::with_room(i).orders, v, |k| {
            (
                k,
                book::Order {
                    price: 1,
                    amount: 1,
                },
            )
        }),
        44 => {
            let mut list: Vec<Item> = Vec::with_capacity(i);
            guarantee_use(list.as_ptr().cast());
            if list.capacity() < i {
                return LESS_ROOM;
            }
            list.extend((0..v).map(|_| Item { hp: 1 }));
            list.len() as i64
        }
        47 => {
            let mut list: Vec<Item> = Vec::with_capacity(N);
            list.extend((0..v).map(|_| Item { hp: 1 }));
            list.iter().map(|item| item.hp).sum()
        }
        _ => std::process::exit(3),
    }
}

fn main() {
    let what = guarantee_case();
    guarantee_answer(check(what, guarantee_value()));
}
