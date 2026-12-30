// The book and the handling of messages, for the measured program and for its test.
use crate::messages::*;
use std::collections::HashMap;
use std::collections::hash_map::Entry;

pub const CAPACITY: usize = if cfg!(capacity = "4096") { 4096 } else { 64 };

#[derive(Clone, Copy)]
pub enum Wrong {
    Exists = 1,
    Full = 2,
    Unknown = 3,
    TooLarge = 4,
    TooMuch = 5,
}

pub struct Order {
    pub price: i64,
    pub amount: i64,
}

pub struct Book {
    pub orders: HashMap<i64, Order>,
    pub cash: i64,
    pub traded: i64,
    pub accepted: i64,
}

// Takes one part from its order. What is left, and the cash after it.
fn take(orders: &mut HashMap<i64, Order>, cash: i64, p: &Part) -> Result<(i64, i64), Wrong> {
    let order = orders
        .get_mut(&p.number)
        .filter(|order| order.amount > 0)
        .ok_or(Wrong::Unknown)?;
    let cash = order
        .price
        .checked_mul(p.amount)
        .and_then(|cost| cash.checked_add(cost))
        .ok_or(Wrong::TooLarge)?;
    if p.amount > order.amount {
        return Err(Wrong::TooMuch);
    }
    order.amount -= p.amount;
    Ok((order.amount, cash))
}

impl Book {
    pub fn new() -> Self {
        Self::with_room(CAPACITY)
    }

    pub fn with_room(room: usize) -> Self {
        Book {
            orders: HashMap::with_capacity(room),
            cash: 0,
            traded: 0,
            accepted: 0,
        }
    }

    // Fills 1 to 8 parts, or none if one is wrong. The parts take from the orders at once,
    // and a wrong one gives back what those before it took. An order with nothing left is
    // not open any more; it goes when all parts are right, so a wrong message moves nothing.
    fn fill(&mut self, parts: &[Part]) -> Result<i64, Wrong> {
        let mut used_up = [0; PARTS_MAX];
        let mut used = 0;
        let mut cash = self.cash;
        let mut total = 0;
        for (done, p) in parts.iter().enumerate() {
            match take(&mut self.orders, cash, p) {
                Ok((left, new_cash)) => {
                    cash = new_cash;
                    total += p.amount;
                    if left == 0 {
                        used_up[used] = p.number;
                        used += 1;
                    }
                }
                Err(why) => {
                    for p in &parts[..done] {
                        if let Some(order) = self.orders.get_mut(&p.number) {
                            order.amount += p.amount;
                        }
                    }
                    return Err(why);
                }
            }
        }
        self.cash = cash;
        self.traded += total;
        for number in &used_up[..used] {
            self.orders.remove(number);
        }
        Ok(total)
    }

    fn change(&mut self, m: &Message, parts: &[Part]) -> Result<i64, Wrong> {
        match m.kind {
            ADD => {
                if self.orders.len() == CAPACITY {
                    return Err(match self.orders.contains_key(&m.number) {
                        true => Wrong::Exists,
                        false => Wrong::Full,
                    });
                }
                let Entry::Vacant(place) = self.orders.entry(m.number) else {
                    return Err(Wrong::Exists);
                };
                place.insert(Order {
                    price: m.price,
                    amount: m.amount,
                });
                Ok(m.amount)
            }
            FILL => self.fill(&[Part {
                number: m.number,
                amount: m.amount,
            }]),
            CANCEL => match self.orders.remove(&m.number) {
                Some(order) => Ok(order.amount),
                None => Err(Wrong::Unknown),
            },
            BASKET => self.fill(&parts[m.number as usize..][..m.amount as usize]),
            _ => panic!("unknown message"),
        }
    }

    // The answer: 8 times the amount, or the reason why the message is wrong.
    pub fn handle(&mut self, m: &Message, parts: &[Part]) -> i64 {
        match self.change(m, parts) {
            Ok(amount) => {
                self.accepted += 1;
                amount * 8
            }
            Err(why) => why as i64,
        }
    }
}
