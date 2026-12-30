package main

import "../common/steps"
import "../maps/keys"
import "table"

// Does the steps of map_steps.c with the map of the measured program.
main :: proc() {
	m := table.make_table(keys.COUNT)
	defer table.delete_table(m)
	for {
		what := steps.step_next()
		key := steps.step_key()
		switch what {
		case 0:
			return
		case 1:
			if value := table.find(&m, key); value != nil do steps.step_answer(value^)
		case 2, 9:
			if value := table.find(&m, key); value != nil {
				steps.step_answer(value^)
				value^ = steps.step_value()
			}
		case 3, 10:
			if v, ok := table.remove(&m, key); ok do steps.step_answer(v)
		case 4:
			table.put(&m, key, steps.step_value())
		case 5:
			for &v in m.values[:m.len] {
				v += steps.step_value()
				steps.step_answer(v)
			}
		case 6:
			steps.step_answer(i64(len(m.places)))
		case 7:
			h := u64(table.hash(key))
			steps.step_answer(i64(h << 32 | h))
		}
	}
}
