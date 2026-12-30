mod book;
#[allow(dead_code)]
mod messages;
use book::Book;
use messages::{Message, PARTS, Part};
use steps::{Step, Steps};

// The steps of book_steps.h, so that they can only be done in their order: there is one list
// of steps, a step ends before the next one is asked for, and each allows only its own calls.
mod steps {
    use super::{Message, PARTS, Part};
    use std::marker::PhantomData;
    use std::sync::atomic::{AtomicBool, Ordering};

    unsafe extern "C" {
        fn step_next() -> i32;
        fn step_book() -> i32;
        fn step_message(m: *mut Message, parts: *mut Part);
        fn step_number() -> i64;
        fn step_answer(v: i64);
        fn step_sums(accepted: i64, cash: i64, traded: i64, open: i64);
        fn step_order(number: i64, price: i64, amount: i64);
    }

    pub struct Steps {
        parts: Box<[Part; PARTS]>,
        ended: bool,
        one_thread: PhantomData<*const ()>,
    }
    pub enum Step<'a> {
        Message(Answer<'a>, Message, &'a [Part]),
        State(State<'a>),
        Find(Orders<'a>, i64),
    }
    type Current<'a> = PhantomData<(&'a (), *const ())>;
    pub struct Answer<'a>(Current<'a>);
    pub struct State<'a>(Current<'a>);
    pub struct Orders<'a>(Current<'a>);

    impl Steps {
        pub fn new() -> Self {
            static TAKEN: AtomicBool = AtomicBool::new(false);
            assert!(!TAKEN.swap(true, Ordering::Relaxed), "the steps are taken");
            Steps {
                parts: Box::new([Part::default(); PARTS]),
                ended: false,
                one_thread: PhantomData,
            }
        }
        // The next step and its book, or None at the end and after it.
        pub fn next(&mut self) -> Option<(usize, Step<'_>)> {
            if self.ended {
                return None;
            }
            // SAFETY: only this value calls C, in one thread, and the last step has ended,
            // since it borrowed this value. A step is asked for before its book.
            let (what, book) = unsafe { (step_next(), step_book() as usize) };
            let step = match what {
                0 => {
                    self.ended = true;
                    return None;
                }
                1 => {
                    let mut m = Message::default();
                    // SAFETY: the step is a message, and there is room for PARTS parts.
                    unsafe { step_message(&mut m, self.parts.as_mut_ptr()) };
                    Step::Message(Answer(PhantomData), m, &self.parts[..])
                }
                2 => Step::State(State(PhantomData)),
                // SAFETY: the step has a number.
                3 => Step::Find(Orders(PhantomData), unsafe { step_number() }),
                _ => panic!("unknown step"),
            };
            Some((book, step))
        }
    }
    impl Answer<'_> {
        pub fn give(self, answer: i64) {
            // SAFETY: this step is a message, and it is answered once.
            unsafe { step_answer(answer) }
        }
    }
    impl<'a> State<'a> {
        pub fn sums(self, accepted: i64, cash: i64, traded: i64, open: i64) -> Orders<'a> {
            // SAFETY: this step is a state, and it gets the sums once.
            unsafe { step_sums(accepted, cash, traded, open) };
            Orders(PhantomData)
        }
    }
    impl Orders<'_> {
        pub fn order(&mut self, number: i64, price: i64, amount: i64) {
            // SAFETY: this step takes orders, and C refuses more than there is room for.
            unsafe { step_order(number, price, amount) }
        }
    }
}

// Does the steps of book_steps.c with two books of the measured program.
fn main() {
    let mut books = [Book::new(), Book::new()];
    let mut steps = Steps::new();
    while let Some((which, step)) = steps.next() {
        let b = &mut books[which];
        match step {
            Step::Message(answer, m, parts) => answer.give(b.handle(&m, parts)),
            Step::State(state) => {
                let mut orders = state.sums(b.accepted, b.cash, b.traded, b.orders.len() as i64);
                for (&number, order) in &b.orders {
                    orders.order(number, order.price, order.amount);
                }
            }
            Step::Find(mut orders, number) => {
                if let Some(order) = b.orders.get(&number) {
                    orders.order(number, order.price, order.amount);
                }
            }
        }
    }
}
