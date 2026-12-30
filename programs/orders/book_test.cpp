#include "../common/book_steps.h"
#include "book.hpp"
#include <vector>

// Does the steps of book_steps.c with two books of the measured program.
int main() {
    std::array<Book, 2> books;
    std::vector<Part> parts(STEP_PARTS);
    while (std::int32_t what = step_next()) {
        Book &b = books[step_book()];
        if (what == STEP_MESSAGE) {
            Message m;
            step_message(&m, parts.data());
            step_answer(b.handle(m, parts));
        } else if (what == STEP_STATE) {
            step_sums(b.accepted, b.cash, b.traded, static_cast<std::int64_t>(b.orders.size()));
            for (const auto &[number, o] : b.orders) step_order(number, o.price, o.amount);
        } else if (auto it = b.orders.find(step_number()); it != b.orders.end()) {
            step_order(it->first, it->second.price, it->second.amount);
        }
    }
}
