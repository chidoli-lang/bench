#ifndef GUARANTEE_H
#define GUARANTEE_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
int32_t guarantee_case(void);
int64_t guarantee_value(void);
void guarantee_answer(int64_t v);
void guarantee_use(const void *p); // so that no compiler leaves out the room behind p
#ifdef __cplusplus
}
#endif
#endif
