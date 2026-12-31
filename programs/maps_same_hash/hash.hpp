// Counted as: pools and maps
#include <cstddef>
#include <cstdint>

// The hash function of the second table (workloads/maps.md): r in both halves.
struct ChosenHash {
    std::size_t operator()(std::int32_t key) const noexcept {
        std::uint32_t k = static_cast<std::uint32_t>(key);
        std::uint64_t r = __builtin_bswap32((k ^ 0x83348E50u) * (k ^ 0xEA583743u));
        return r << 32 | r;
    }
};
