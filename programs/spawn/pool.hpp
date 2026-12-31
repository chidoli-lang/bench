// Counted as: pools and maps
// A pool with room for a fixed number of objects. An object keeps its place until it
// is removed. The version of a place grows with each object put there and with each
// one removed, so it is odd while an object is there, and the handle of a removed
// object finds nothing, whoever has the place now.
#pragma once
#include "../common/checks.h"
#include <cstddef>
#include <cstdint>
#include <optional>
#include <stdexcept>
#include <vector>

// Only a pool makes handles; one that no pool made finds nothing.
class Handle {
    template <typename T>
    friend class Pool;
    std::uint32_t place = 0, version = 0;
    Handle(std::uint32_t p, std::uint32_t v) : place(p), version(v) {}

public:
    Handle() = default;
};

template <typename T>
class Pool {
    struct Slot {
        T object;
        std::uint32_t version = 0, next_free = 0;
    };
    static constexpr std::uint32_t none = UINT32_MAX;
    std::vector<Slot> slots;
    std::uint32_t used = 0; // the places from used on never had an object
    std::uint32_t free = none; // the first free place below used

public:
    explicit Pool(std::int64_t room) {
        // Counted as: checks
        if (room < 1 || room >= none) throw std::length_error("no pool with this room");
        // Counted as: pools and maps
        slots.resize(static_cast<std::size_t>(room));
    }

    Handle insert(const T &object) {
        std::uint32_t place = free;
        if (place != none) {
            free = slots[place].next_free;
        } else {
            // Counted as: checks
            if (used == slots.size()) throw std::length_error("the pool is full");
            // Counted as: pools and maps
            place = used++;
        }
        Slot &s = slots[place];
        s.object = object;
        s.version = add_u32(s.version, 1);
        return {place, s.version};
    }

    // nullptr if the object was removed.
    T *find(Handle h) {
        if (h.place >= used || slots[h.place].version != h.version) return nullptr;
        return &slots[h.place].object;
    }

    // Nothing if the object was removed before.
    std::optional<T> remove(Handle h) {
        T *object = find(h);
        if (!object) return std::nullopt;
        std::optional<T> removed = *object;
        Slot &s = slots[h.place];
        s.version = add_u32(s.version, 1);
        s.next_free = free;
        free = h.place;
        return removed;
    }

    template <typename F>
    void for_each(F f) {
        for (std::uint32_t place = 0; place < used; place++) {
            if (slots[place].version % 2 == 1) f(slots[place].object);
        }
    }
};
