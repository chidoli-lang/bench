// The checks that C and C++ do not have, written by hand. With CHECKS (the class
// "same checks") they stop the program; without it they are the plain operations.
#ifndef CHECKS_H
#define CHECKS_H
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#ifdef CHECKS
__attribute__((noreturn, cold)) static inline void stop(const char *what) {
    fprintf(stderr, "%s\n", what);
    abort();
}
static inline int64_t add(int64_t a, int64_t b) {
    int64_t r;
    if (__builtin_add_overflow(a, b, &r)) stop("integer overflow");
    return r;
}
// The index i of an array with n elements.
static inline int64_t at(int64_t i, int64_t n) {
    if (i < 0 || i >= n) stop("index outside");
    return i;
}
#else
static inline int64_t add(int64_t a, int64_t b) { return a + b; }
static inline int64_t at(int64_t i, int64_t n) {
    (void)n;
    return i;
}
#endif
#endif
