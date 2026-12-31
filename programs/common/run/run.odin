// The functions of run.h, and the checks of overflow that Odin has no option for.
package run

import "base:intrinsics"

foreign import objects "system:c"

@(default_calling_convention = "c")
foreign objects {
	bench_bias :: proc() -> i64 ---
	bench_start :: proc(number: i64) ---
	bench_stop :: proc() -> i32 ---
	bench_put_i64 :: proc(v: i64) ---
	bench_put_f32 :: proc(v: f32) ---
	bench_put_f64 :: proc(v: f64) ---
	bench_finish :: proc() ---
}

// Columns with room for `count` objects. The library gives none, without a word, for a number
// below 0, so this looks first.
make_columns :: proc($T: typeid, count: int) -> #soa[]T {
	// Counted as: checks
	if count < 0 do panic("no memory")
	// Counted as: task
	columns, err := make(#soa[]T, count)
	if err != nil do panic("no memory")
	return columns
}

// Counted as: checks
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

mul :: #force_inline proc(a, b: i64) -> i64 {
	when CHECKS {
		r, over := intrinsics.overflow_mul(a, b)
		if over do panic("integer overflow in a multiplication")
		return r
	} else {
		return a * b
	}
}

to_u32 :: #force_inline proc(a: i64) -> u32 {
	when CHECKS {
		if a < 0 || a > i64(max(u32)) do panic("integer overflow")
	}
	return u32(a)
}

add_i32 :: #force_inline proc(a, b: i32) -> i32 {
	when CHECKS {
		r, over := intrinsics.overflow_add(a, b)
		if over do panic("integer overflow")
		return r
	} else {
		return a + b
	}
}

sub_i32 :: #force_inline proc(a, b: i32) -> i32 {
	when CHECKS {
		r, over := intrinsics.overflow_sub(a, b)
		if over do panic("integer overflow")
		return r
	} else {
		return a - b
	}
}
