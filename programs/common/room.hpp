// Asks a map for room. The library turns the number into a double and back, and with the
// largest numbers gets 0 without a word, so this looks first.
#pragma once
#include <cstddef>
#include <cstdint>
#include <stdexcept>

template <class Map> void reserve(Map &map, std::int64_t count) {
    // Counted as: checks
    if (count < 0 || static_cast<std::size_t>(count) > map.max_size()) throw std::length_error("no room for so many");
    // Counted as: task
    map.reserve(static_cast<std::size_t>(count));
}
