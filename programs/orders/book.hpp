// The book and the handling of messages, for the measured program and for its test.
#pragma once
#include "../../shared/orders_messages.h"
#include "../common/checks.h"
#include "../common/room.hpp"
#include <array>
#include <cstdint>
#include <cstdlib>
#include <span>
#include <unordered_map>

enum Reason : std::int64_t { exists = 1, full = 2, unknown = 3, too_large = 4, too_much = 5 };

struct Order {
    std::int64_t price, amount;
};

class Book {
    // Fills 1 to 8 parts, or none if one is wrong. The parts take from the orders at once,
    // and a wrong one gives back what those before it took. An order with nothing left is
    // not open any more; it goes when all parts are right, so a wrong message moves nothing.
    std::int64_t fill(std::span<const Part> parts) {
        std::array<Order *, ORDERS_PARTS_MAX> from;
        std::array<std::int64_t, ORDERS_PARTS_MAX> used_up;
        std::size_t done = 0, used = 0;
        std::int64_t new_cash = cash, total = 0, why = 0;
        for (const Part &p : parts) {
            auto it = orders.find(p.number);
            std::int64_t cost;
            if (it == orders.end() || it->second.amount == 0) why = unknown;
            else if (__builtin_mul_overflow(it->second.price, p.amount, &cost) || __builtin_add_overflow(new_cash, cost, &new_cash)) why = too_large;
            else if (p.amount > it->second.amount) why = too_much;
            if (why) break;
            Order &o = it->second;
            o.amount -= p.amount;
            total = add(total, p.amount);
            from[done++] = &o;
            if (o.amount == 0) used_up[used++] = p.number;
        }
        if (why) {
            while (done > 0) {
                done--;
                from[done]->amount = add(from[done]->amount, parts[done].amount);
            }
            return why;
        }
        cash = new_cash;
        traded = add(traded, total);
        for (std::size_t i = 0; i < used; i++) orders.erase(used_up[i]);
        return mul(total, 8);
    }

    std::int64_t change(const Message &m, std::span<const Part> parts) {
        switch (m.kind) {
        case ORDERS_ADD:
            if (orders.size() == CAPACITY) return orders.contains(m.number) ? exists : full;
            if (!orders.try_emplace(m.number, Order{m.price, m.amount}).second) return exists;
            return mul(m.amount, 8);
        case ORDERS_FILL: {
            const Part one[] = {{m.number, m.amount}};
            return fill(one);
        }
        case ORDERS_CANCEL: {
            auto it = orders.find(m.number);
            if (it == orders.end()) return unknown;
            std::int64_t left = it->second.amount;
            orders.erase(it);
            return mul(left, 8);
        }
        case ORDERS_BASKET: return fill(parts.subspan(at_lanes(m.number, m.amount, static_cast<std::int64_t>(parts.size())), m.amount));
        default: std::abort();
        }
    }

public:
    std::unordered_map<std::int64_t, Order> orders;
    std::int64_t cash = 0, traded = 0, accepted = 0;

    Book() { reserve(orders, CAPACITY); }

    // The answer: 8 times the amount, or the reason why the message is wrong.
    std::int64_t handle(const Message &m, std::span<const Part> parts) {
        std::int64_t answer = change(m, parts);
        if (answer >= 8) accepted = add(accepted, 1);
        return answer;
    }
};
