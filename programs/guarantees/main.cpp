// See programs/guarantees.txt. The functions and types are those of the measured programs.
#include "../../shared/sprites_draw.h"
#include "../common/checks.h"
#include "../common/guarantee.h"
#include "../maps/task.hpp"
#include "../maps_same_hash/hash.hpp"
#define CAPACITY 64
#include "../orders/book.hpp"
#include "../particles_lanes/lanes.hpp"
#include "../spawn/pool.hpp"
#include <array>
#include <cstdio>
#include <functional>
#include <span>
#include <string_view>
#include <unordered_map>
#include <vector>

struct Item {
    std::int64_t hp;
    double pos;
};
constexpr std::int64_t less_room = -1; // an answer that is never right
constexpr std::int64_t n = 4, many = 20, tile_count = 240;
enum class Tile : std::uint8_t { floor, wall, nest };

// How many keys a map has after room was asked for and as many were added. Adding makes room
// when there is too little, so it is asked for before.
template <class M, class Value> static std::int64_t filled_map(std::int64_t v, Value value) {
    M map;
    reserve(map, v);
    if (static_cast<double>(map.bucket_count()) * static_cast<double>(map.max_load_factor()) < static_cast<double>(v)) return less_room;
    guarantee_use(&map);
    for (std::int64_t i = 0; i < v; i++) map.emplace(static_cast<typename M::key_type>(i), value);
    return static_cast<std::int64_t>(map.size());
}

static std::int64_t check(std::int32_t what, std::int64_t v) {
    std::array<Item, n> fixed{};
    std::array<Tile, tile_count> tiles{};
    constexpr std::string_view text = "abcd";
    std::vector<std::int64_t> longs(n), numbers(many);
    std::vector<std::int32_t> ints(n);
    std::vector<Item> items(n);
    std::vector<float> floats(n), lanes(many);
    std::vector<std::uint8_t> bytes(n);
    for (int i = 0; i < n; i++) {
        fixed[i].hp = items[i].hp = longs[i] = ints[i] = 10 * i;
        floats[i] = static_cast<float>(10 * i);
        bytes[i] = static_cast<std::uint8_t>(10 * i);
    }
    for (int i = 0; i < many; i++) numbers[i] = i, lanes[i] = static_cast<float>(i);
    for (int i = 0; i < tile_count; i++) tiles[i] = static_cast<Tile>(i % 3);
    std::int64_t sum = 0;
    switch (what) {
    case 1: return add(v < 0 ? INT64_MIN + 5 : INT64_MAX - 5, v);
    case 3: return mul(v, 4294967296);
    case 4: return add_i32(v < 0 ? INT32_MIN + 5 : INT32_MAX - 5, static_cast<std::int32_t>(v));
    case 5: return sub_i32(v < 0 ? INT32_MAX - 5 : INT32_MIN + 5, static_cast<std::int32_t>(v));
    case 6: return sub_i32(0, static_cast<std::int32_t>(v));
    case 7: return add_u32(static_cast<std::uint32_t>(v), 1);
    case 8: return to_u32(v);
    case 20: fixed[v].hp += 1; return fixed[v].hp;
    case 21: longs[v] += 1; return longs[v];
    case 22: ints[v] += 1; return ints[v];
    case 23: items[v].hp += 1; return items[v].hp;
    case 24: floats[v] += 1; return static_cast<std::int64_t>(floats[v]);
    case 25: bytes[v] += 1; return bytes[v];
    case 27: return static_cast<std::int64_t>(tiles[v]);
    case 28: return text[v];
    case 29: {
        f32x8 eight = load(lanes, v);
        for (int i = 0; i < LANES; i++) sum += static_cast<std::int64_t>(eight[i]);
        return sum;
    }
    case 30:
        store(lanes, v, filled(100));
        for (float x : lanes) sum += static_cast<std::int64_t>(x);
        return sum;
    case 31: {
        std::span<const std::int64_t> all = numbers;
        for (std::int64_t x : all.subspan(at_lanes(v, 8, static_cast<std::int64_t>(all.size())), 8)) sum += x;
        return sum;
    }
    case 32: {
        std::span<const std::int64_t> all = numbers;
        for (std::int64_t x : all.subspan(at_lanes(12, v, static_cast<std::int64_t>(all.size())), v)) sum += x;
        return sum;
    }
    case 40: {
        std::vector<std::int64_t> list(v);
        guarantee_use(list.data());
        list[v - 1] = v;
        return list[v - 1];
    }
    case 41: {
        Pool<Item> pool(v);
        guarantee_use(&pool);
        for (std::int64_t i = 0; i < v; i++) pool.insert({i, 0});
        pool.for_each([&](Item &) { sum++; });
        return sum;
    }
    case 42: return filled_map<Map<std::hash<std::int32_t>>>(v, std::int64_t{1});
    case 50: return filled_map<Map<ChosenHash>>(v, std::int64_t{1});
    case 51: return filled_map<decltype(Book::orders)>(v, decltype(Book::orders)::mapped_type{1, 1});
    case 44: {
        std::vector<Rect> rects;
        rects.reserve(v);
        if (static_cast<std::int64_t>(rects.capacity()) < v) return less_room;
        guarantee_use(rects.data());
        for (std::int64_t i = 0; i < v; i++) rects.push_back({});
        return static_cast<std::int64_t>(rects.size());
    }
    case 47: {
        std::vector<Rect> rects;
        rects.reserve(n);
        for (std::int64_t i = 0; i < v; i++) rects.push_back({.x = 1});
        for (const Rect &r : rects) sum += r.x;
        return sum;
    }
    default: std::exit(3);
    }
}

int main() {
#if defined CHECKS && !defined _GLIBCXX_ASSERTIONS && !defined _LIBCPP_HARDENING_MODE
    std::fputs("the library makes no checks\n", stderr);
    return 4;
#endif
    std::int32_t what = guarantee_case();
    guarantee_answer(check(what, guarantee_value()));
}
