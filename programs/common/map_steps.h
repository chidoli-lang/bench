// The test of the maps: one list of steps for all languages, in map_steps.c. The test
// program of a language asks for each step and does it with its map, with the type, the
// room and the calls of the measured program: STEP_FIND, STEP_REPLACE, STEP_REMOVE,
// STEP_ADD and STEP_CHANGE are those of its frames.
#ifndef MAP_STEPS_H
#define MAP_STEPS_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
// The program calls step_answer with what stands here.
enum {
    STEP_END,
    STEP_FIND,    // the value of the key, if it is there
    STEP_REPLACE, // the old value of the key, which is there; it becomes step_value()
    STEP_REMOVE,  // the value that the key had; it is there
    STEP_ADD,     // nothing; the key is not there and gets step_value()
    STEP_CHANGE,  // the new value of every key, in any order, after adding step_value() to it
    STEP_ROOM,    // how large the map is, as its library says it; nothing if it does not
    STEP_HASH,    // the hash value that the map gets for the key
    STEP_FREE,    // the places without a key or a trace of one, if removed keys leave traces
    // The same calls with a key that is not there: no answer, and nothing changes.
    STEP_REPLACE_MISSING,
    STEP_REMOVE_MISSING,
};
// Checks the last step and gives the next one.
int32_t step_next(void);
int32_t step_key(void);
int64_t step_value(void);
void step_answer(int64_t v);
#ifdef __cplusplus
}
#endif
#endif
