mod book;
mod messages;
#[path = "../common/run.rs"]
mod run;
use book::{Book, CAPACITY};
use messages::*;
use run::*;

const FRAMES: usize = 1050;

#[derive(Clone, Copy, Default)]
struct Results {
    answers: u64,
    accepted: i64,
    cash: i64,
    traded: i64,
    open: i64,
}

fn step(b: &mut Book, messages: &[Message], parts: &[Part]) -> Results {
    let mut answers = 0u64;
    for m in messages {
        answers = answers
            .wrapping_mul(31)
            .wrapping_add(b.handle(m, parts) as u64);
    }
    Results {
        answers,
        accepted: b.accepted,
        cash: b.cash,
        traded: b.traded,
        open: b.orders.len() as i64,
    }
}

fn put_state(b: &Book, source: &Source) {
    let numbers = source.numbers();
    assert_eq!(numbers.len(), b.orders.len());
    for number in numbers {
        let order = &b.orders[&number];
        bench_put_i64(number);
        bench_put_i64(order.price);
        bench_put_i64(order.amount);
    }
}

fn main() {
    let mut messages = [Message::default(); MESSAGES];
    let mut parts = [Part::default(); PARTS];
    let mut results = [Results::default(); FRAMES];
    let mut book = Book::new();
    let mut source = Source::open(CAPACITY, bench_bias()).expect("no messages");
    for frame in 0..FRAMES {
        source.frame(&mut messages, &mut parts);
        bench_start(frame as i64);
        results[frame] = step(&mut book, &messages, &parts);
        let due = bench_stop() as usize;
        if due != 0 {
            for r in &results[frame + 1 - due..=frame] {
                for v in [r.answers as i64, r.accepted, r.cash, r.traded, r.open] {
                    bench_put_i64(v);
                }
            }
            put_state(&book, &source);
        }
    }
    bench_finish();
}
