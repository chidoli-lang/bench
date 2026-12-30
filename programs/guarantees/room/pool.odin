// The room of the pool of `spawn` is part of its type. programs/guarantees.sh compiles this with
// a number that a type can have, and with one that it cannot.
package main

import hm "core:container/handle_map"
import "core:os"

Object :: struct {
	handle: hm.Handle64,
	hp:     i64,
}

pool: hm.Static_Handle_Map(#config(ROOM, 0) + 1, Object, hm.Handle64)

main :: proc() {
	for _ in 0 ..< 100 {
		if _, ok := hm.add(&pool, Object{}); !ok do os.exit(1)
	}
	os.exit(100)
}
