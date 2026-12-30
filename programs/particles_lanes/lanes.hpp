// Eight f32 of a vector at once, from the element i on.
#pragma once
#include "lanes.h"
#include <cstddef>
#include <cstdint>
#include <vector>

static f32x8 load(const std::vector<float> &v, std::size_t i) {
    return load8(v.data(), static_cast<std::int64_t>(i), static_cast<std::int64_t>(v.size()));
}
static void store(std::vector<float> &v, std::size_t i, f32x8 lanes) {
    store8(v.data(), static_cast<std::int64_t>(i), static_cast<std::int64_t>(v.size()), lanes);
}
