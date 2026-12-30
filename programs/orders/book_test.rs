mod book;
#[allow(dead_code)]
mod messages;
use book::Book;
use messages::{Message, PARTS, Part};

// The functions of book_steps.h.
unsafe extern "C" {
    safe fn step_next() -> i32;
    safe fn step_book() -> i32;
    safe fn step_message(m: &mut Message, parts: &mut [Part; PARTS]);
    safe fn step_number() -> i64;
    safe fn step_answer(v: i64);
    safe fn step_sums(accepted: i64, cash: i64, traded: i64, open: i64);
    safe fn step_order(number: i64, price: i64, amount: i64);
}

// Does the steps of book_steps.c with two books of the measured program.
fn main() {
    let mut books = [Book::new(), Book::new()];
    let mut parts = [Part::default(); PARTS];
    loop {
        let what = step_next();
        let b = &mut books[step_book() as usize];
        match what {
            0 => return,
            1 => {
                let mut m = Message::default();
                step_message(&mut m, &mut parts);
                step_answer(b.handle(&m, &parts));
            }
            2 => {
                step_sums(b.accepted, b.cash, b.traded, b.orders.len() as i64);
                for (&number, order) in &b.orders {
                    step_order(number, order.price, order.amount);
                }
            }
            3 => {
                let number = step_number();
                if let Some(order) = b.orders.get(&number) {
                    step_order(number, order.price, order.amount);
                }
            }
            _ => panic!("unknown step"),
        }
    }
}
