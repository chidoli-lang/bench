// Prints workloads/maps_hash.txt: a key, h, r and the 64-bit forms of the hash
// function that the second table of maps uses (workloads/maps.md).
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>

int main(void) {
    static const int32_t keys[] = {0, 1, 2, 12345, 1000000007, INT32_MAX, INT32_MIN, -12345, -2, -1};
    for (size_t i = 0; i < sizeof keys / sizeof *keys; i++) {
        uint32_t k = (uint32_t)keys[i];
        uint32_t h = (k ^ UINT32_C(0x83348E50)) * (k ^ UINT32_C(0xEA583743));
        uint32_t r = h >> 24 | (h >> 8 & 0xFF00) | (h << 8 & 0xFF0000) | h << 24;
        printf("%" PRId32 " %08" PRIX32 " %08" PRIX32 " %016" PRIX64 " %016" PRIX64 "\n", keys[i], h, r,
               (uint64_t)h << 32 | h, (uint64_t)r << 32 | r);
    }
    return 0;
}
