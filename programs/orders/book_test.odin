package main

import "book"

foreign import objects "system:c"

// The functions of book_steps.h.
@(default_calling_convention = "c")
foreign objects {
	step_next :: proc() -> i32 ---
	step_book :: proc() -> i32 ---
	step_message :: proc(m: ^book.Message, parts: [^]book.Part) ---
	step_number :: proc() -> i64 ---
	step_answer :: proc(v: i64) ---
	step_sums :: proc(accepted, cash, traded, open: i64) ---
	step_order :: proc(number, price, amount: i64) ---
}

// Does the steps of book_steps.c with two books of the measured program.
main :: proc() {
	books := [2]book.Book{book.make_book(), book.make_book()}
	defer for b in books do book.delete_book(b)
	parts: [book.MESSAGES * book.PARTS_MAX]book.Part
	for {
		what := step_next()
		b := &books[step_book()]
		switch what {
		case 0:
			return
		case 1:
			m: book.Message
			step_message(&m, &parts[0])
			step_answer(book.handle(b, m, parts[:]))
		case 2:
			step_sums(b.accepted, b.cash, b.traded, i64(len(b.orders)))
			for number, o in b.orders do step_order(number, o.price, o.amount)
		case 3:
			number := step_number()
			if o, open := b.orders[number]; open do step_order(number, o.price, o.amount)
		case:
			panic("unknown step")
		}
	}
}
