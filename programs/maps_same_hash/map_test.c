#include "../common/map_steps.h"
#include "table.h"

int main(void) {
    struct Table map = table_new(100000);
    for (int32_t what; (what = step_next()) != STEP_END;) {
        int32_t key = step_key();
        int64_t *value, removed;
        switch (what) {
        case STEP_FIND:
            if ((value = table_find(&map, key))) step_answer(*value);
            break;
        case STEP_REPLACE:
        case STEP_REPLACE_MISSING:
            if (!(value = table_find(&map, key))) break;
            step_answer(*value);
            *value = step_value();
            break;
        case STEP_REMOVE:
        case STEP_REMOVE_MISSING:
            if (table_remove(&map, key, &removed)) step_answer(removed);
            break;
        case STEP_ADD: table_put(&map, key, step_value()); break;
        case STEP_CHANGE:
            for (int64_t row = 0; row < map.len; row++) step_answer(map.values[row] = wrap_add(map.values[row], step_value()));
            break;
        case STEP_ROOM: step_answer((int64_t)map.mask + 1); break;
        case STEP_HASH: step_answer((int64_t)((uint64_t)table_hash(key) << 32 | table_hash(key))); break;
        }
    }
    table_free(&map);
}
