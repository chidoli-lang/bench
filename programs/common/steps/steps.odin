// The functions of map_steps.h.
package steps

foreign import objects "system:c"

@(default_calling_convention = "c")
foreign objects {
	step_next :: proc() -> i32 ---
	step_key :: proc() -> i32 ---
	step_value :: proc() -> i64 ---
	step_answer :: proc(v: i64) ---
}
