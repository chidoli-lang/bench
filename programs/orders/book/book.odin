// The book and the handling of messages, for the measured program and for its test.
package book

import "../../common/run"
import "base:intrinsics"

foreign import objects "system:c"

@(default_calling_convention = "c")
foreign objects {
	orders_open :: proc(capacity, bias: i64) -> ^Source ---
	orders_frame :: proc(source: ^Source, messages: [^]Message, parts: [^]Part) ---
	orders_count :: proc(source: ^Source) -> i64 ---
	orders_number :: proc(source: ^Source, i: i64) -> i64 ---
	orders_close :: proc(source: ^Source) ---
}

CAPACITY :: #config(CAPACITY, 64)
MESSAGES :: 1000
PARTS_MAX :: 8

Source :: struct {}

Kind :: enum i64 {
	Add,
	Fill,
	Cancel,
	Basket,
}

Message :: struct {
	kind:                  Kind,
	number, price, amount: i64,
}

Part :: struct {
	number, amount: i64,
}

Reason :: enum i64 {
	None,
	Exists,
	Full,
	Unknown,
	Too_Large,
	Too_Much,
}

Order :: struct {
	price, amount: i64,
}

Book :: struct {
	orders:                 map[i64]Order,
	cash, traded, accepted: i64,
}

make_book :: proc() -> Book {
	orders, err := make(map[i64]Order, CAPACITY)
	if err != nil do panic("no memory")
	return Book{orders = orders}
}

delete_book :: proc(b: Book) {
	delete(b.orders)
}

// Fills 1 to 8 parts, or none if one is wrong. The parts take from the orders at once, and
// a wrong one gives back what those before it took. An order with nothing left is not open
// any more; it goes when all parts are right, so a wrong message moves nothing.
@(private)
fill :: proc(b: ^Book, parts: []Part) -> (total: i64, why: Reason) {
	from: [PARTS_MAX]^Order
	used_up: [PARTS_MAX]i64
	done, used: int
	cash := b.cash
	for p in parts {
		o, open := &b.orders[p.number]
		if !open || o.amount == 0 {
			why = .Unknown
			break
		}
		cost, sum: i64
		over: bool
		cost, over = intrinsics.overflow_mul(o.price, p.amount)
		if !over do sum, over = intrinsics.overflow_add(cash, cost)
		if over {
			why = .Too_Large
			break
		}
		if p.amount > o.amount {
			why = .Too_Much
			break
		}
		cash = sum
		o.amount -= p.amount
		total = run.add(total, p.amount)
		from[done] = o
		done += 1
		if o.amount == 0 {
			used_up[used] = p.number
			used += 1
		}
	}
	if why != .None {
		for o, i in from[:done] do o.amount = run.add(o.amount, parts[i].amount)
		return
	}
	b.cash = cash
	b.traded = run.add(b.traded, total)
	for number in used_up[:used] do delete_key(&b.orders, number)
	return
}

@(private)
change :: proc(b: ^Book, m: Message, parts: []Part) -> (amount: i64, why: Reason) {
	switch m.kind {
	case .Add:
		if len(b.orders) == CAPACITY do return 0, m.number in b.orders ? .Exists : .Full
		_, o, added, err := map_entry(&b.orders, m.number)
		if err != nil do panic("no memory")
		if !added do return 0, .Exists
		o^ = Order{m.price, m.amount}
		return m.amount, .None
	case .Fill:
		return fill(b, {{m.number, m.amount}})
	case .Cancel:
		// All zero if it was not there; no open order has the amount 0.
		_, o := delete_key(&b.orders, m.number)
		if o.amount == 0 do return 0, .Unknown
		return o.amount, .None
	case .Basket:
		return fill(b, parts[m.number:][:m.amount])
	}
	panic("unknown message")
}

// The answer: 8 times the amount, or the reason why the message is wrong.
handle :: proc(b: ^Book, m: Message, parts: []Part) -> i64 {
	amount, why := change(b, m, parts)
	if why != .None do return i64(why)
	b.accepted = run.add(b.accepted, 1)
	return run.mul(amount, 8)
}
