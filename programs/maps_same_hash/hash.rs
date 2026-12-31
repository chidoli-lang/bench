// Counted as: pools and maps
use std::hash::{BuildHasherDefault, Hasher};

pub type ChosenHash = BuildHasherDefault<Same>;

// The hash function of the second table (workloads/maps.md): r in both halves.
#[derive(Default)]
pub struct Same(u64);

impl Hasher for Same {
    fn write_i32(&mut self, key: i32) {
        let k = key as u32;
        let h = (k ^ 0x83348E50).wrapping_mul(k ^ 0xEA583743);
        let r = h.swap_bytes() as u64;
        self.0 = r << 32 | r;
    }
    fn write(&mut self, _: &[u8]) {
        unreachable!("only for keys of the type i32");
    }
    fn finish(&self) -> u64 {
        self.0
    }
}
