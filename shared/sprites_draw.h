// The drawing function of the workload `sprites`, one object file for all
// languages. Its time is part of the frame.
#ifndef SPRITES_DRAW_H
#define SPRITES_DRAW_H
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

struct Screen;
struct Rect {
    int32_t x, y, width, height;
    uint32_t color;
};

struct Screen *sprites_open(int32_t width, int32_t height); // NULL if it fails
// Returns the sum of color * (256 * y + x + 1) over the rectangles, modulo 2^64,
// so that a call left out is noticed even if later ones hide what it drew.
uint64_t sprites_draw(struct Screen *screen, const struct Rect *rects, int64_t count);
uint32_t sprites_hash(const struct Screen *screen);
// Copies all pixels, row by row, for the correctness run only.
void sprites_copy(const struct Screen *screen, uint32_t *pixels);
void sprites_close(struct Screen *screen);
#ifdef __cplusplus
}
#endif
#endif
