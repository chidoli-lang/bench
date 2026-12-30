// A number that is added where the pages in workloads/ say so. It is always 0, but
// a compiler sees only this declaration: the function is compiled alone and never
// together with a program.
#ifndef BIAS_H
#define BIAS_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
int64_t bench_bias(void);
#ifdef __cplusplus
}
#endif
#endif
