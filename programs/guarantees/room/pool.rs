// The room of the pool of `spawn` is a u32. programs/guarantees.sh compiles this with a number
// that fits, and with one that does not.
#[path = "../../spawn/pool.rs"]
#[allow(dead_code)]
mod pool;

fn main() {
    let mut pool = pool::Pool::with_room(include!(env!("ROOM")));
    for _ in 0..100 {
        pool.insert(1i64);
    }
    std::process::exit(100);
}
