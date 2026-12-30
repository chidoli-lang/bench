#include "../common/pool_steps.h"
#include "pool.hpp"

struct Entity {
    float x, y, vx, vy;
    std::int64_t hp;
};

int main() {
    Pool<Entity> pool(160'000);
    std::vector<Handle> handles(900'000);
    while (std::int32_t what = step_next()) {
        if (what == STEP_INSERT) {
            std::int64_t v = step_value();
            handles[step_handle()] = pool.insert({.x = static_cast<float>(v % 4096), .y = 0, .vx = 0, .vy = 0, .hp = v});
        } else if (what == STEP_FIND) {
            if (const Entity *e = pool.find(handles[step_handle()])) step_object(e->hp, e->x);
        } else if (what == STEP_REMOVE) {
            if (auto e = pool.remove(handles[step_handle()])) step_object(e->hp, e->x);
        } else {
            pool.for_each([](Entity &e) { step_object(e.hp, e.x); });
        }
    }
}
