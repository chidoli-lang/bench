// The task of `maps`, for the map of the standard library with any hash function.
#include "../common/checks.h"
#include "../common/room.hpp"
#include "../common/run.h"
#include <array>
#include <cstdint>
#include <unordered_map>
#include <utility>
#include <vector>

constexpr std::int64_t count = 100'000;
constexpr std::int64_t batch = count / 10;
constexpr std::int64_t frames = 1050;

template <class Hash> using Map = std::unordered_map<std::int32_t, std::int64_t, Hash>;

template <class Hash> Map<Hash> new_map() {
    Map<Hash> map;
    reserve(map, count);
    return map;
}

static std::int32_t key_of(std::int64_t i) {
    std::uint32_t x = to_u32(i) * 0x9E3779B1u;
    x ^= x >> 15;
    x *= 0x85EBCA77u;
    x ^= x >> 13;
    return static_cast<std::int32_t>(x);
}

template <class Hash> struct World {
    Map<Hash> map = new_map<Hash>();
    std::vector<std::int32_t> lookup = std::vector<std::int32_t>(count);
    std::vector<std::int32_t> live = std::vector<std::int32_t>(count);
    std::vector<std::int64_t> turn = std::vector<std::int64_t>(batch);
};

struct Results {
    std::int64_t looked = 0, found = 0, replaced = 0, removed = 0, sum = 0;
};

// With checks the operator [] of the library stops at an index outside.
template <class T> void shuffle(std::vector<T> &list, std::int64_t &rng) {
    for (std::size_t s = list.size() - 1; s > 0; s--) {
        rng = add(mul(rng, 1103515245), 12345) % 2147483647;
        std::swap(list[s], list[rng % add(s, 1)]);
    }
}

template <class Hash> void first_state(World<Hash> &w, std::int64_t bias) {
    for (std::int64_t i = 0; i < count; i++) {
        std::int32_t key = key_of(add(i, bias));
        w.map.emplace(key, add(add(mul(i, 17) % 1000, 1), bias));
        w.live[i] = key;
        w.lookup[i] = i % 4 == 0 ? key_of(add(add(count, i), bias)) : key;
    }
    for (std::int64_t k = 0; k < batch; k++) w.turn[k] = k;
    std::int64_t rng = add(123456789, bias);
    shuffle(w.lookup, rng);
    shuffle(w.live, rng);
    shuffle(w.turn, rng);
}

template <class Hash> Results step(World<Hash> &w, std::int64_t n) {
    std::int64_t offset = mul(n, batch) % count;
    Results r;
    for (std::int32_t key : w.lookup) {
        std::int64_t v = n;
        if (auto it = w.map.find(key); it != w.map.end()) {
            v = it->second;
            r.found = add(r.found, 1);
        }
        r.looked = wrap_add(wrap_mul(r.looked, 31), v);
    }

    for (std::int64_t k = 0; k < batch; k++) {
        std::int32_t q = w.live[add(add(offset, batch), k) % count];
        if (auto it = w.map.find(q); it != w.map.end()) {
            r.replaced = wrap_add(r.replaced, it->second);
            it->second = wrap_add(wrap_mul(q, 7), add(n, k));
        }
    }

    for (std::int64_t k = 0; k < batch; k++) {
        if (auto it = w.map.find(w.live[add(offset, k) % count]); it != w.map.end()) {
            r.removed = wrap_add(r.removed, it->second);
            w.map.erase(it);
        }
    }

    for (std::int64_t k = 0; k < batch; k++) {
        std::int32_t q = w.live[add(offset, w.turn[k]) % count];
        w.map.emplace(q, wrap_add(r.removed, wrap_add(wrap_mul(q, 3), add(n, k))));
    }

    std::int64_t delta = add(n % 5, -2);
    for (auto &[key, value] : w.map) {
        value = wrap_add(value, delta);
        r.sum = wrap_add(r.sum, value);
    }
    return r;
}

template <class Hash> void put_state(const World<Hash> &w) {
    for (std::int32_t key : w.live) {
        if (auto it = w.map.find(key); it != w.map.end()) bench_put_i64(it->second);
    }
}

template <class Hash> void run() {
    World<Hash> w;
    std::array<Results, frames> results{};
    first_state(w, bench_bias());
    for (std::int64_t frame = 0; frame < frames; frame++) {
        bench_start(frame);
        results[frame] = step(w, frame);
        std::int32_t due = bench_stop();
        if (due == 0) continue;
        for (std::int64_t i = frame + 1 - due; i <= frame; i++) {
            const Results &r = results[i];
            for (std::int64_t v : {r.looked, r.found, r.replaced, r.removed, r.sum}) bench_put_i64(v);
        }
        put_state(w);
    }
    bench_finish();
}
