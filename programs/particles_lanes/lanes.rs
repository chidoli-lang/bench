// Eight f32 at once. The SIMD types of the library are not in the stable version, so this
// uses its functions for each processor (std::arch). An array of eight goes in and out, so
// no index can be outside.
pub const LANES: usize = 8;

// Counted as: task, on x86_64
#[cfg(target_arch = "x86_64")]
mod cpu {
    use std::arch::x86_64::*;

    #[derive(Clone, Copy)]
    pub struct Lanes(__m256);
    #[derive(Clone, Copy)]
    pub struct Mask(__m256);

    // SAFETY, for all: the build asks for a processor with AVX2, and refuses another.
    #[cfg(not(target_feature = "avx2"))]
    compile_error!("needs AVX2");

    impl Lanes {
        pub fn filled(x: f32) -> Self {
            Lanes(unsafe { _mm256_set1_ps(x) })
        }
        pub fn load(from: &[f32; 8]) -> Self {
            Lanes(unsafe { _mm256_loadu_ps(from.as_ptr()) })
        }
        pub fn store(self, to: &mut [f32; 8]) {
            unsafe { _mm256_storeu_ps(to.as_mut_ptr(), self.0) }
        }
        pub fn add(self, b: Self) -> Self {
            Lanes(unsafe { _mm256_add_ps(self.0, b.0) })
        }
        pub fn sub(self, b: Self) -> Self {
            Lanes(unsafe { _mm256_sub_ps(self.0, b.0) })
        }
        pub fn mul(self, b: Self) -> Self {
            Lanes(unsafe { _mm256_mul_ps(self.0, b.0) })
        }
        pub fn less(self, b: Self) -> Mask {
            Mask(unsafe { _mm256_cmp_ps::<_CMP_LT_OQ>(self.0, b.0) })
        }
        // Changes the sign where the mask is set.
        pub fn negated_where(self, m: Mask) -> Self {
            Lanes(unsafe { _mm256_xor_ps(self.0, _mm256_and_ps(m.0, _mm256_set1_ps(-0.0))) })
        }
    }

    impl Mask {
        pub fn none() -> Self {
            Mask(unsafe { _mm256_setzero_ps() })
        }
        pub fn or(self, b: Self) -> Self {
            Mask(unsafe { _mm256_or_ps(self.0, b.0) })
        }
    }
}

// Counted as: task, on aarch64
// The registers have four lanes, so eight are two of them.
#[cfg(target_arch = "aarch64")]
mod cpu {
    use std::arch::aarch64::*;

    #[derive(Clone, Copy)]
    pub struct Lanes(float32x4_t, float32x4_t);
    #[derive(Clone, Copy)]
    pub struct Mask(uint32x4_t, uint32x4_t);

    // SAFETY, for all: every processor of this kind that Rust builds for here has NEON.
    #[cfg(not(target_feature = "neon"))]
    compile_error!("needs NEON");

    impl Lanes {
        pub fn filled(x: f32) -> Self {
            let v = unsafe { vdupq_n_f32(x) };
            Lanes(v, v)
        }
        pub fn load(from: &[f32; 8]) -> Self {
            let p = from.as_ptr();
            unsafe { Lanes(vld1q_f32(p), vld1q_f32(p.add(4))) }
        }
        pub fn store(self, to: &mut [f32; 8]) {
            let p = to.as_mut_ptr();
            unsafe {
                vst1q_f32(p, self.0);
                vst1q_f32(p.add(4), self.1);
            }
        }
        pub fn add(self, b: Self) -> Self {
            unsafe { Lanes(vaddq_f32(self.0, b.0), vaddq_f32(self.1, b.1)) }
        }
        pub fn sub(self, b: Self) -> Self {
            unsafe { Lanes(vsubq_f32(self.0, b.0), vsubq_f32(self.1, b.1)) }
        }
        pub fn mul(self, b: Self) -> Self {
            unsafe { Lanes(vmulq_f32(self.0, b.0), vmulq_f32(self.1, b.1)) }
        }
        pub fn less(self, b: Self) -> Mask {
            unsafe { Mask(vcltq_f32(self.0, b.0), vcltq_f32(self.1, b.1)) }
        }
        // Changes the sign where the mask is set.
        pub fn negated_where(self, m: Mask) -> Self {
            unsafe {
                Lanes(
                    vbslq_f32(m.0, vnegq_f32(self.0), self.0),
                    vbslq_f32(m.1, vnegq_f32(self.1), self.1),
                )
            }
        }
    }

    impl Mask {
        pub fn none() -> Self {
            let v = unsafe { vdupq_n_u32(0) };
            Mask(v, v)
        }
        pub fn or(self, b: Self) -> Self {
            unsafe { Mask(vorrq_u32(self.0, b.0), vorrq_u32(self.1, b.1)) }
        }
    }
}

// Counted as: task
pub use cpu::{Lanes, Mask};
