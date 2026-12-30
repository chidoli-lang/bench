package main

import "../common/run"
import "book"

FRAMES :: 1050

Results :: struct {
	answers:                      u64,
	accepted, cash, traded, open: i64,
}

step :: proc(b: ^book.Book, messages: []book.Message, parts: []book.Part) -> Results {
	answers: u64
	for m in messages do answers = answers * 31 + u64(book.handle(b, m, parts))
	return Results{answers, b.accepted, b.cash, b.traded, i64(len(b.orders))}
}

put_state :: proc(b: ^book.Book, source: ^book.Source) {
	count := book.orders_count(source)
	if count != i64(len(b.orders)) do panic("other orders than expected")
	for i in 0 ..< count {
		number := book.orders_number(source, i)
		o, open := b.orders[number]
		if !open do panic("an order is missing")
		for v in ([?]i64{number, o.price, o.amount}) do run.bench_put_i64(v)
	}
}

main :: proc() {
	b := book.make_book()
	defer book.delete_book(b)
	source := book.orders_open(book.CAPACITY, run.bench_bias())
	if source == nil do panic("no messages")
	defer book.orders_close(source)
	messages: [book.MESSAGES]book.Message
	parts: [book.MESSAGES * book.PARTS_MAX]book.Part
	results: [FRAMES]Results
	for frame in i64(0) ..< FRAMES {
		book.orders_frame(source, &messages[0], &parts[0])
		run.bench_start(frame)
		results[frame] = step(&b, messages[:], parts[:])
		due := i64(run.bench_stop())
		if due == 0 do continue
		for r in results[frame + 1 - due:frame + 1] {
			for v in ([?]i64{i64(r.answers), r.accepted, r.cash, r.traded, r.open}) do run.bench_put_i64(v)
		}
		put_state(&b, source)
	}
	run.bench_finish()
}
