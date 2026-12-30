// See programs/instructions.sh. The same in each language.
#include "../common/guarantee.h"
#include "../particles_lanes/lanes.hpp"
#include <algorithm>
#include <cstddef>
#include <cstdint>
#include <span>
#include <vector>

constexpr std::size_t count = 1000;

// Each has code of its own, which programs/instructions.sh reads.
#define PROBE extern "C" __attribute__((noinline))

PROBE void advance(std::span<float> x, std::span<const float> v) {
    for (std::size_t i = 0; i < x.size(); i++) x[i] += v[i] * 0.25f;
}
PROBE void back(std::vector<float> &x, const std::vector<float> &v, std::size_t n) {
    for (std::size_t i = 0; i + LANES <= n; i += LANES) store(x, i, load(x, i) - load(v, i));
}
PROBE void larger(std::span<std::uint32_t> p, std::span<const std::uint32_t> q) {
    for (std::size_t i = 0; i < p.size(); i++) p[i] = std::max(p[i], q[i]);
}
PROBE void mix(std::span<std::uint32_t> p, std::span<const std::uint32_t> q, std::span<const std::uint32_t> r) {
    for (std::size_t i = 0; i < p.size(); i++) p[i] = p[i] ^ q[i] ^ r[i];
}
PROBE std::uint64_t chain(std::span<const std::uint64_t> y, std::uint64_t h) {
    for (std::uint64_t k : y) h = (h >> (k & 63)) ^ (k & ~h);
    return h;
}

int main() {
    std::vector<float> x(count), v(count);
    std::vector<std::uint32_t> p(count), q(count), r(count);
    std::vector<std::uint64_t> y(count);
    std::int64_t from = guarantee_value();
    for (std::size_t k = 0; k < count; k++) {
        auto i = static_cast<std::int64_t>(k);
        x[k] = static_cast<float>(i + from);
        v[k] = static_cast<float>(i % 7);
        p[k] = static_cast<std::uint32_t>((i * 37 + from) % 1000);
        q[k] = static_cast<std::uint32_t>(i * 91 % 1000);
        r[k] = static_cast<std::uint32_t>(i + from);
        y[k] = static_cast<std::uint64_t>(i + from) * 1234567890123;
    }
    auto n = static_cast<std::size_t>(guarantee_case());
    advance(std::span(x).first(n), v);
    back(x, v, n);
    larger(std::span(p).first(n), q);
    std::int64_t sum = 0;
    for (std::size_t i = 0; i < count; i++) sum += static_cast<std::int64_t>(x[i] * 4) + p[i];
    guarantee_answer(sum);
    mix(std::span(p).first(n), q, r);
    sum = 0;
    for (std::uint32_t k : p) sum += k;
    guarantee_answer(sum);
    guarantee_answer(static_cast<std::int64_t>(chain(std::span(y).first(n), 1) >> 1));
}
