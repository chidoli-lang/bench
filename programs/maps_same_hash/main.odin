package main

import "../common/run"
import "../maps/keys"
import "table"

first_map :: proc(bias: i64) -> table.Table {
	m := table.make_table(keys.COUNT)
	for i in i64(0) ..< keys.COUNT do table.put(&m, keys.key_of(run.add(i, bias)), keys.first_value(i, bias))
	return m
}

step :: proc(m: ^table.Table, l: keys.Lists, n: i64) -> (r: keys.Results) {
	offset := run.mul(n, keys.BATCH) % keys.COUNT
	for key in l.lookup {
		v := n
		if value := table.find(m, key); value != nil {
			v = value^
			r.found = run.add(r.found, 1)
		}
		r.looked = r.looked * 31 + v
	}

	for k in i64(0) ..< keys.BATCH {
		q := l.live[run.add(run.add(offset, keys.BATCH), k) % keys.COUNT]
		if value := table.find(m, q); value != nil {
			r.replaced += value^
			value^ = i64(q) * 7 + run.add(n, k)
		}
	}

	for k in i64(0) ..< keys.BATCH {
		if v, ok := table.remove(m, l.live[run.add(offset, k) % keys.COUNT]); ok do r.removed += v
	}

	for turn, k in l.turn {
		q := l.live[run.add(offset, turn) % keys.COUNT]
		table.put(m, q, r.removed + (i64(q) * 3 + run.add(n, i64(k))))
	}

	delta := run.add(n % 5, -2)
	for &v in m.values[:m.len] {
		v += delta
		r.sum += v
	}
	return
}

main :: proc() {
	bias := run.bench_bias()
	m := first_map(bias)
	defer table.delete_table(m)
	lists := keys.make_lists(bias)
	defer keys.delete_lists(lists)
	results: [keys.FRAMES]keys.Results
	for frame in i64(0) ..< keys.FRAMES {
		run.bench_start(frame)
		results[frame] = step(&m, lists, frame)
		due := i64(run.bench_stop())
		if due == 0 do continue
		keys.put_results(results[frame + 1 - due:frame + 1])
		for key in lists.live {
			if value := table.find(&m, key); value != nil do run.bench_put_i64(value^)
		}
	}
	run.bench_finish()
}
