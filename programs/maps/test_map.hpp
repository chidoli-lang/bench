#include "../common/map_steps.h"
#include "task.hpp"

// Does the steps of map_steps.c with the map of the measured program.
template <class Hash> void test_map() {
    Map<Hash> map = new_map<Hash>();
    while (std::int32_t what = step_next()) {
        std::int32_t key = step_key();
        switch (what) {
        case STEP_FIND:
            if (auto it = map.find(key); it != map.end()) step_answer(it->second);
            break;
        case STEP_REPLACE:
        case STEP_REPLACE_MISSING:
            if (auto it = map.find(key); it != map.end()) {
                step_answer(it->second);
                it->second = step_value();
            }
            break;
        case STEP_REMOVE:
        case STEP_REMOVE_MISSING:
            if (auto it = map.find(key); it != map.end()) {
                step_answer(it->second);
                map.erase(it);
            }
            break;
        case STEP_ADD: map.emplace(key, step_value()); break;
        case STEP_CHANGE:
            for (auto &[k, value] : map) {
                value = wrap_add(value, step_value());
                step_answer(value);
            }
            break;
        case STEP_ROOM: step_answer(static_cast<std::int64_t>(map.bucket_count())); break;
        case STEP_HASH: step_answer(static_cast<std::int64_t>(map.hash_function()(key))); break;
        }
    }
}
