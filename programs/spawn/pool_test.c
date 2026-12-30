#include "../common/pool_steps.h"
#include "pool.h"

enum { COUNT = 160000, HANDLES = 900000 };

int main(void) {
    struct Pool pool = pool_new(COUNT);
    struct Handle *handles = calloc(HANDLES, sizeof *handles);
    if (!handles) abort();
    for (int32_t what; (what = step_next()) != STEP_END;) {
        if (what == STEP_INSERT) {
            int64_t v = step_value();
            struct Entity e = {.x = (float)(v % 4096), .y = (float)(v % 1021), .vx = (float)(v % 509), .vy = (float)(v % 251), .hp = v};
            handles[step_handle()] = pool_insert(&pool, e);
        } else if (what == STEP_FIND) {
            const struct Entity *e = pool_find(&pool, handles[step_handle()]);
            if (e) step_object(e->hp, e->x, e->y, e->vx, e->vy);
        } else if (what == STEP_REMOVE) {
            struct Entity e;
            if (pool_remove(&pool, handles[step_handle()], &e)) step_object(e.hp, e.x, e.y, e.vx, e.vy);
        } else {
            for (uint32_t place = 0; place < pool.used; place++) {
                const struct Entity *e = pool_at(&pool, place);
                if (e) step_object(e->hp, e->x, e->y, e->vx, e->vy);
            }
        }
    }
    free(handles);
    free(pool.slots);
}
