// Prints each key of its input and the hash value that the map of Chidoli gives it.
// GENERATED is the C code that Chidoli makes from main.chi. Its hash function returns
// the highest bits; here nothing is shifted away, so it is the whole value.
#define main chidoli_main
#include GENERATED
#undef main

int main(void) {
    for (int key; scanf("%d", &key) == 1;) printf("%d %08X\n", key, chd_map_short_home((uint32_t)key, 0));
}
