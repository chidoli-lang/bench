package main

import "../common/steps"
import "keys"

// Does the steps of map_steps.c with the map of the measured program.
main :: proc() {
	m := make(map[i32]i64, keys.COUNT)
	defer delete(m)
	for {
		what := steps.step_next()
		key := steps.step_key()
		switch what {
		case 0:
			return
		case 1:
			if v, ok := m[key]; ok do steps.step_answer(v)
		case 2, 9:
			if v, ok := &m[key]; ok {
				steps.step_answer(v^)
				v^ = steps.step_value()
			}
		case 3:
			if k, v := delete_key(&m, key); k == key do steps.step_answer(v)
		case 10:
			// The library gives 0 and 0 if the key is not there.
			if k, v := delete_key(&m, key); k != 0 || v != 0 do steps.step_answer(v)
		case 4:
			m[key] = steps.step_value()
		case 5:
			for _, &v in m {
				v += steps.step_value()
				steps.step_answer(v)
			}
		case 6:
			steps.step_answer(i64(cap(m)))
		}
	}
}
