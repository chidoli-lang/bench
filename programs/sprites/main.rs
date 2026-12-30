#[path = "../common/run.rs"]
mod run;
mod screen;
use run::*;
use screen::{Rect, Screen};

const COUNT: usize = 64_000;
const FRAMES: usize = 1050;
const WIDTH: usize = 20;
const HEIGHT: usize = 12;
const TILE: i32 = 8;

struct Sprite {
    x: i32,
    y: i32,
    vx: i32,
    vy: i32,
    timer: i32,
    color: u32,
}

#[derive(Clone, Copy, PartialEq)]
enum Tile {
    Floor,
    Wall,
    Nest,
}

type Room = [Tile; WIDTH * HEIGHT];

const ROOM_TEXT: &str = concat!(
    "####################",
    "#..................#",
    "#.N..............N.#",
    "#..................#",
    "#....####..####....#",
    "#....#........#....#",
    "#....#........#....#",
    "#....####..####....#",
    "#..................#",
    "#.N..............N.#",
    "#..................#",
    "####################",
);

fn read_room(text: &str) -> Room {
    let mut room = [Tile::Floor; WIDTH * HEIGHT];
    assert_eq!(text.len(), room.len());
    for (tile, c) in room.iter_mut().zip(text.bytes()) {
        *tile = match c {
            b'#' => Tile::Wall,
            b'N' => Tile::Nest,
            _ => Tile::Floor,
        };
    }
    room
}

fn next(rng: &mut u32) -> u32 {
    *rng ^= *rng << 13;
    *rng ^= *rng >> 17;
    *rng ^= *rng << 5;
    *rng
}

fn first_state(bias: i64) -> Vec<Sprite> {
    let mut rng = u32::try_from(2463534242 + bias).expect("integer overflow");
    (0..COUNT as i64)
        .map(|i| Sprite {
            x: 16 + (next(&mut rng) % 128) as i32,
            y: 16 + (next(&mut rng) % 64) as i32,
            vx: if (i + bias) % 2 == 0 { -1 } else { 1 },
            vy: if (i + bias) % 3 == 0 { -1 } else { 1 },
            timer: ((i + bias) % 16) as i32,
            color: (0x204060 + ((i * 2654435761) & 0x00ffffff)) as u32,
        })
        .collect()
}

fn is_wall(room: &Room, x: i32, y: i32) -> bool {
    if x < 0 || y < 0 {
        return true;
    }
    let (column, row) = ((x / TILE) as usize, (y / TILE) as usize);
    if column >= WIDTH || row >= HEIGHT {
        return true;
    }
    room[row * WIDTH + column] == Tile::Wall
}

fn update(s: &mut Sprite, room: &Room) {
    let x = s.x + s.vx;
    if is_wall(room, x, s.y) {
        s.vx = -s.vx;
    } else {
        s.x = x;
    }
    let y = s.y + s.vy;
    if is_wall(room, s.x, y) {
        s.vy = -s.vy;
    } else {
        s.y = y;
    }
    if s.timer > 0 {
        s.timer -= 1;
    } else {
        s.timer = 15;
        s.color ^= 0x00102030;
    }
}

fn step(sprites: &mut [Sprite], room: &Room, rects: &mut Vec<Rect>, screen: &mut Screen) -> u64 {
    for s in sprites.iter_mut() {
        update(s, room);
    }
    rects.clear();
    rects.extend(sprites.iter().map(|s| Rect {
        x: s.x,
        y: s.y,
        width: 1,
        height: 1,
        color: s.color,
    }));
    screen.draw(rects)
}

fn put_state(sprites: &[Sprite], screen: &Screen) {
    for s in sprites {
        for v in [s.x, s.y, s.vx, s.vy, s.timer] {
            bench_put_i64(v.into());
        }
        bench_put_i64(s.color.into());
    }
    bench_put_i64(screen.hash().into());
}

fn main() {
    let room = read_room(ROOM_TEXT);
    let mut screen = Screen::open(WIDTH as i32 * TILE, HEIGHT as i32 * TILE).unwrap();
    let mut rects = Vec::with_capacity(COUNT);
    let mut sprites = first_state(bench_bias());
    let mut results = [0; FRAMES];
    for frame in 0..FRAMES {
        bench_start(frame as i64);
        results[frame] = step(&mut sprites, &room, &mut rects, &mut screen);
        let due = bench_stop() as usize;
        if due != 0 {
            for &r in &results[frame + 1 - due..=frame] {
                bench_put_i64(r as i64);
            }
            put_state(&sprites, &screen);
        }
    }
    bench_finish();
}
