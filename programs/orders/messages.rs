// The functions of shared/orders_messages.h.
use std::ptr::NonNull;

pub const MESSAGES: usize = 1000;
pub const PARTS_MAX: usize = 8;
pub const PARTS: usize = MESSAGES * PARTS_MAX;

pub const ADD: i64 = 0;
pub const FILL: i64 = 1;
pub const CANCEL: i64 = 2;
pub const BASKET: i64 = 3;

#[repr(C)]
#[derive(Clone, Copy, Default)]
pub struct Message {
    pub kind: i64,
    pub number: i64,
    pub price: i64,
    pub amount: i64,
}

#[repr(C)]
#[derive(Clone, Copy, Default)]
pub struct Part {
    pub number: i64,
    pub amount: i64,
}

#[repr(C)]
struct RawSource {
    _inside: [u8; 0],
}

unsafe extern "C" {
    safe fn orders_open(capacity: i64, bias: i64) -> Option<NonNull<RawSource>>;
    fn orders_frame(source: *mut RawSource, messages: *mut Message, parts: *mut Part);
    fn orders_count(source: *const RawSource) -> i64;
    fn orders_number(source: *const RawSource, i: i64) -> i64;
    fn orders_close(source: *mut RawSource);
}

pub struct Source(NonNull<RawSource>);

impl Source {
    pub fn open(capacity: usize, bias: i64) -> Option<Self> {
        orders_open(capacity as i64, bias).map(Source)
    }
    pub fn frame(&mut self, messages: &mut [Message; MESSAGES], parts: &mut [Part; PARTS]) {
        // SAFETY: the source is open, and C writes at most so many of each.
        unsafe { orders_frame(self.0.as_ptr(), messages.as_mut_ptr(), parts.as_mut_ptr()) }
    }
    // The numbers of the orders that must be open.
    pub fn numbers(&self) -> impl ExactSizeIterator<Item = i64> {
        // SAFETY: the source is open, and every i is below the count.
        let count = unsafe { orders_count(self.0.as_ptr()) } as i32;
        (0..count).map(|i| unsafe { orders_number(self.0.as_ptr(), i as i64) })
    }
}

impl Drop for Source {
    fn drop(&mut self) {
        // SAFETY: the source is open, and nothing uses it after this.
        unsafe { orders_close(self.0.as_ptr()) }
    }
}
