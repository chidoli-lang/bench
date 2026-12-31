// Counted as: checks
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
static inline int64_t mul(int64_t a, int64_t b) {
    int64_t r;
    if (__builtin_mul_overflow(a, b, &r)) stop("integer overflow in a multiplication");
    return r;
}
static inline uint32_t add_u32(uint32_t a, uint32_t b) {
    uint32_t r;
    if (__builtin_add_overflow(a, b, &r)) stop("integer overflow");
    return r;
}
static inline uint32_t to_u32(int64_t a) {
    if (a < 0 || a > UINT32_MAX) stop("integer overflow");
    return (uint32_t)a;
}
static inline int32_t add_i32(int32_t a, int32_t b) {
    int32_t r;
    if (__builtin_add_overflow(a, b, &r)) stop("integer overflow");
    return r;
}
static inline int32_t sub_i32(int32_t a, int32_t b) {
    int32_t r;
    if (__builtin_sub_overflow(a, b, &r)) stop("integer overflow");
    return r;
}
// The index i of an array with n elements.
static inline int64_t at(int64_t i, int64_t n) {
    if (i < 0 || i >= n) stop("index outside");
    return i;
}
// The same for `lanes` elements from i on, which are read or written at once.
static inline int64_t at_lanes(int64_t i, int64_t lanes, int64_t n) {
    if (i < 0 || lanes <= 0 || n < lanes || i > n - lanes) stop("index outside");
    return i;
}
#else
static inline int64_t add(int64_t a, int64_t b) { return a + b; }
static inline int64_t mul(int64_t a, int64_t b) { return a * b; }
static inline uint32_t add_u32(uint32_t a, uint32_t b) { return a + b; }
static inline int32_t add_i32(int32_t a, int32_t b) { return a + b; }
static inline int32_t sub_i32(int32_t a, int32_t b) { return a - b; }
static inline uint32_t to_u32(int64_t a) { return (uint32_t)a; }
static inline int64_t at(int64_t i, int64_t n) {
    (void)n;
    return i;
}
static inline int64_t at_lanes(int64_t i, int64_t lanes, int64_t n) {
    (void)lanes, (void)n;
    return i;
}
#endif
// Counted as: task
// Zeroed room for `count` elements. It never gives less than that.
static inline void *room(int64_t count, size_t size) {
    void *p = count > 0 ? calloc((size_t)count, size) : NULL; // calloc refuses a product that is too large
    // Counted as: checks
    if (!p) {
        fprintf(stderr, "no room for so many\n");
        abort();
    }
    // Counted as: task
    return p;
}
// +w and *w of the pages: modulo 2^64, never checked.
static inline int64_t wrap_add(int64_t a, int64_t b) { return (int64_t)((uint64_t)a + (uint64_t)b); }
static inline int64_t wrap_mul(int64_t a, int64_t b) { return (int64_t)((uint64_t)a * (uint64_t)b); }
#endif
