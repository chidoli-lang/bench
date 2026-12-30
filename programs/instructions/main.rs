// See programs/instructions.sh. The same in each language.
#[cfg(any(target_feature = "avx2", target_arch = "aarch64"))]
#[allow(dead_code, unused_imports)]
#[path = "../particles_lanes/lanes.rs"]
mod lanes;

// For instructions_base only, since the functions for AVX2 cannot be compiled without it.
#[cfg(not(any(target_feature = "avx2", target_arch = "aarch64")))]
mod lanes {
    pub const LANES: usize = 8;
    pub struct Lanes([f32; 8]);
    impl Lanes {
        pub fn load(from: &[f32; 8]) -> Self {
            Lanes(*from)
        }
        pub fn sub(self, b: Self) -> Self {
            Lanes(std::array::from_fn(|i| self.0[i] - b.0[i]))
        }
        pub fn store(self, to: &mut [f32; 8]) {
            *to = self.0;
        }
    }
}

use lanes::{LANES, Lanes};

unsafe extern "C" {
    safe fn guarantee_case() -> i32;
    safe fn guarantee_value() -> i64;
    safe fn guarantee_answer(v: i64);
}

const COUNT: i64 = 1000;

// Each has code of its own, which programs/instructions.sh reads.
#[inline(never)]
#[unsafe(no_mangle)]
fn advance(x: &mut [f32], v: &[f32]) {
    for (x, v) in x.iter_mut().zip(v) {
        *x += v * 0.25;
    }
}

#[inline(never)]
#[unsafe(no_mangle)]
fn back(x: &mut [f32], v: &[f32]) {
    for (x, v) in x
        .as_chunks_mut::<LANES>()
        .0
        .iter_mut()
        .zip(v.as_chunks::<LANES>().0)
    {
        Lanes::load(x).sub(Lanes::load(v)).store(x);
    }
}

#[inline(never)]
#[unsafe(no_mangle)]
fn larger(p: &mut [u32], q: &[u32]) {
    for (p, q) in p.iter_mut().zip(q) {
        *p = (*p).max(*q);
    }
}

#[inline(never)]
#[unsafe(no_mangle)]
fn mix(p: &mut [u32], q: &[u32], r: &[u32]) {
    for ((p, q), r) in p.iter_mut().zip(q).zip(r) {
        *p = *p ^ q ^ r;
    }
}

#[inline(never)]
#[unsafe(no_mangle)]
fn chain(y: &[u64], mut h: u64) -> u64 {
    for k in y {
        h = (h >> (k & 63)) ^ (k & !h);
    }
    h
}

fn main() {
    let from = guarantee_value();
    let mut x: Vec<f32> = (0..COUNT).map(|i| (i + from) as f32).collect();
    let v: Vec<f32> = (0..COUNT).map(|i| (i % 7) as f32).collect();
    let mut p: Vec<u32> = (0..COUNT)
        .map(|i| ((i * 37 + from) % 1000) as u32)
        .collect();
    let q: Vec<u32> = (0..COUNT).map(|i| (i * 91 % 1000) as u32).collect();
    let r: Vec<u32> = (0..COUNT).map(|i| (i + from) as u32).collect();
    let y: Vec<u64> = (0..COUNT)
        .map(|i| (i + from) as u64 * 1234567890123)
        .collect();
    let n = guarantee_case() as usize;
    advance(&mut x[..n], &v);
    back(&mut x[..n], &v);
    larger(&mut p[..n], &q);
    guarantee_answer(
        x.iter()
            .zip(&p)
            .map(|(x, p)| (x * 4.0) as i64 + i64::from(*p))
            .sum(),
    );
    mix(&mut p[..n], &q, &r);
    guarantee_answer(p.iter().map(|p| i64::from(*p)).sum());
    guarantee_answer((chain(&y[..n], 1) >> 1) as i64);
}
