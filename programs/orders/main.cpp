#include "../common/run.h"
#include "book.hpp"
#include <memory>
#include <vector>

constexpr std::int64_t frames = 1050;

struct Results {
    std::uint64_t answers = 0;
    std::int64_t accepted = 0, cash = 0, traded = 0, open = 0;
};

static Results step(Book &b, const std::vector<Message> &messages, const std::vector<Part> &parts) {
    std::uint64_t answers = 0;
    for (const Message &m : messages) answers = answers * 31 + static_cast<std::uint64_t>(b.handle(m, parts));
    return {answers, b.accepted, b.cash, b.traded, static_cast<std::int64_t>(b.orders.size())};
}

static void put_state(const Book &b, const Orders *source) {
    std::int64_t count = orders_count(source);
    if (count != static_cast<std::int64_t>(b.orders.size())) std::abort();
    for (std::int64_t i = 0; i < count; i++) {
        std::int64_t number = orders_number(source, i);
        const Order &o = b.orders.at(number);
        for (std::int64_t v : {number, o.price, o.amount}) bench_put_i64(v);
    }
}

int main() {
    Book book;
    std::vector<Message> messages(ORDERS_MESSAGES);
    std::vector<Part> parts(ORDERS_MESSAGES * ORDERS_PARTS_MAX);
    std::array<Results, frames> results{};
    std::unique_ptr<Orders, decltype(&orders_close)> source(orders_open(CAPACITY, bench_bias()), orders_close);
    if (!source) std::abort();
    for (std::int64_t frame = 0; frame < frames; frame++) {
        orders_frame(source.get(), messages.data(), parts.data());
        bench_start(frame);
        results[frame] = step(book, messages, parts);
        std::int32_t due = bench_stop();
        if (due == 0) continue;
        for (std::int64_t i = frame + 1 - due; i <= frame; i++) {
            const Results &r = results[i];
            for (std::int64_t v : {static_cast<std::int64_t>(r.answers), r.accepted, r.cash, r.traded, r.open}) bench_put_i64(v);
        }
        put_state(book, source.get());
    }
    bench_finish();
}
