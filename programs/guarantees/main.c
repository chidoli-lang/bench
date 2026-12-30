// See programs/guarantees.txt. The functions and types are those of the measured programs.
#include "../common/guarantee.h"
#include "../maps_same_hash/table.h"
#include "../particles_lanes/lanes.h"
#include "../spawn/pool.h"
#include "../sprites/rects.h"
// The table of `orders` has the same names.
#undef TABLE_H
#define Table OrderTable
#define table_new order_table_new
#define table_free order_table_free
#define table_place order_table_place
#define table_find order_table_find
#define table_add order_table_add
#define table_remove order_table_remove
#include "../orders/table.h"
#undef Table
#undef table_new
#undef table_free
#undef table_place
#undef table_find
#undef table_add
#undef table_remove

struct Item {
    int64_t hp;
    double pos;
};
enum { N = 4, MANY = 20, TILES = 240 };

static int64_t check(int32_t what, int64_t v) {
    static struct Item fixed[N];
    static uint8_t tiles[TILES];
    static const char text[] = "abcd";
    int64_t *longs = room(N, sizeof *longs), *numbers = room(MANY, sizeof *numbers);
    int32_t *ints = room(N, sizeof *ints);
    struct Item *items = room(N, sizeof *items);
    float *floats = room(N, sizeof *floats), *lanes = room(MANY, sizeof *lanes);
    uint8_t *bytes = room(N, sizeof *bytes);
    for (int i = 0; i < N; i++) {
        fixed[i].hp = items[i].hp = longs[i] = ints[i] = 10 * i;
        floats[i] = (float)(10 * i);
        bytes[i] = (uint8_t)(10 * i);
    }
    for (int i = 0; i < MANY; i++) numbers[i] = i, lanes[i] = (float)i;
    for (int i = 0; i < TILES; i++) tiles[i] = (uint8_t)(i % 3);
    int64_t sum = 0;
    switch (what) {
    case 1: return add(v < 0 ? INT64_MIN + 5 : INT64_MAX - 5, v);
    case 3: return mul(v, INT64_C(4294967296));
    case 4: return add_i32(v < 0 ? INT32_MIN + 5 : INT32_MAX - 5, (int32_t)v);
    case 5: return sub_i32(v < 0 ? INT32_MAX - 5 : INT32_MIN + 5, (int32_t)v);
    case 6: return sub_i32(0, (int32_t)v);
    case 7: return add_u32((uint32_t)v, 1);
    case 8: return to_u32(v);
    case 20: fixed[at(v, N)].hp += 1; return fixed[at(v, N)].hp;
    case 21: longs[at(v, N)] += 1; return longs[at(v, N)];
    case 22: ints[at(v, N)] += 1; return ints[at(v, N)];
    case 23: items[at(v, N)].hp += 1; return items[at(v, N)].hp;
    case 24: floats[at(v, N)] += 1; return (int64_t)floats[at(v, N)];
    case 25: bytes[at(v, N)] += 1; return bytes[at(v, N)];
    case 27: return tiles[at(v, TILES)];
    case 28: return text[at(v, N)];
    case 29: {
        f32x8 eight = load8(lanes, v, MANY);
        for (int i = 0; i < LANES; i++) sum += (int64_t)eight[i];
        return sum;
    }
    case 30:
        store8(lanes, v, MANY, filled(100));
        for (int i = 0; i < MANY; i++) sum += (int64_t)lanes[i];
        return sum;
    case 31: {
        const int64_t *part = &numbers[at_lanes(v, 8, MANY)];
        for (int i = 0; i < 8; i++) sum += part[i];
        return sum;
    }
    case 32: {
        const int64_t *part = &numbers[at_lanes(12, v, MANY)];
        for (int64_t i = 0; i < v; i++) sum += part[at(i, v)];
        return sum;
    }
    case 34: {
        struct Pool pool = pool_new(N);
        for (int i = 0; i < N; i++) pool_insert(&pool, (struct Entity){.hp = 10 * i});
        struct Entity *e = pool_at(&pool, (uint32_t)v);
        return e ? e->hp : -1;
    }
    case 40: {
        int64_t *list = room(v, sizeof *list);
        guarantee_use(list);
        list[v - 1] = v;
        return list[v - 1];
    }
    case 41: {
        struct Pool pool = pool_new(v);
        guarantee_use(pool.slots);
        for (int64_t i = 0; i < v; i++) pool_insert(&pool, (struct Entity){.hp = i});
        return pool.used;
    }
    case 42: {
        struct Table t = table_new(v);
        guarantee_use(t.places), guarantee_use(t.keys), guarantee_use(t.values);
        for (int64_t i = 0; i < v; i++) table_put(&t, (int32_t)i, i);
        return t.len;
    }
    case 43: {
        struct OrderTable t = order_table_new(v);
        guarantee_use(t.places), guarantee_use(t.orders);
        for (int64_t i = 0; i < v; i++) order_table_add(&t, order_table_place(&t, i), (struct Order){i, 1, 1});
        return t.len;
    }
    case 44: {
        struct Rects rects = rects_new(v);
        guarantee_use(rects.items);
        for (int64_t i = 0; i < v; i++) rects_append(&rects, (struct Rect){.x = 1});
        return rects.count;
    }
    case 46: {
        struct Rects rects = rects_new(N);
        for (int64_t i = 0; i < v; i++) rects_append(&rects, (struct Rect){.x = 1});
        return rects.count;
    }
    default: exit(3);
    }
}

int main(void) {
    int32_t what = guarantee_case();
    guarantee_answer(check(what, guarantee_value()));
}
