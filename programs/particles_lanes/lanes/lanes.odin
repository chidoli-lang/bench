// Eight f32 of a slice at once, from the element i on.
package lanes

import "base:intrinsics"
import "core:simd"

LANES :: 8

// The slice stops the program if one of the eight elements from i on is outside.
load :: #force_inline proc(xs: []f32, i: int) -> simd.f32x8 {
	return intrinsics.unaligned_load((^simd.f32x8)(raw_data(xs[i:i + LANES])))
}

store :: #force_inline proc(xs: []f32, i: int, v: simd.f32x8) {
	intrinsics.unaligned_store((^simd.f32x8)(raw_data(xs[i:i + LANES])), v)
}
