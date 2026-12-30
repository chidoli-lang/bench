// The functions of run.h, and the check of overflow that Odin has no option for.
package run

import "base:intrinsics"

foreign import objects "system:c"

@(default_calling_convention = "c")
foreign objects {
	bench_bias :: proc() -> i64 ---
	bench_clock :: proc() -> i64 ---
	bench_frame :: proc(number, time: i64) -> i32 ---
	bench_put_i64 :: proc(v: i64) ---
	bench_put_f32 :: proc(v: f32) ---
	bench_end :: proc() ---
}

CHECKS :: #config(CHECKS, false)

// With CHECKS (the class "same checks") an overflow stops the program.
add :: #force_inline proc(a, b: i64) -> i64 {
	when CHECKS {
		r, over := intrinsics.overflow_add(a, b)
		if over do panic("integer overflow")
		return r
	} else {
		return a + b
	}
}
