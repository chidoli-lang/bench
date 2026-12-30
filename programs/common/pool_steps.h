// The test of the pools: one list of steps for all languages, in pool_steps.c. The
// test program of a language asks for each step and does it with its pool. It uses
// the pool only from outside, with the types and the room of the measured program.
#ifndef POOL_STEPS_H
#define POOL_STEPS_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
enum {
    STEP_END,
    STEP_INSERT, // an object with hp = v and x = f32(v % 4096), v = step_value()
    STEP_FIND,   // the object of a handle: step_object if there is one
    STEP_REMOVE, // remove the object of a handle: step_object if there was one
    STEP_ALL,    // step_object for each object in the pool, in any order
};
// Checks the last step and gives the next one.
int32_t step_next(void);
// The number of the handle: where to keep it at an insertion, which one to use
// otherwise. From 0 to 899,999.
int64_t step_handle(void);
int64_t step_value(void);
void step_object(int64_t hp, float x);
#ifdef __cplusplus
}
#endif
#endif
