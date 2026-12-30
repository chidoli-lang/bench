// The drawing function of the workload `sprites`, one object file for all
// languages. Its time is part of the frame.
#ifndef SPRITES_DRAW_H
#define SPRITES_DRAW_H
#include <stdint.h>

struct Screen;
struct Rect {
    int32_t x, y, width, height;
    uint32_t color;
};

struct Screen *sprites_open(int32_t width, int32_t height); // NULL if it fails
void sprites_draw(struct Screen *screen, const struct Rect *rects, int64_t count);
uint32_t sprites_hash(const struct Screen *screen);
void sprites_close(struct Screen *screen);
#endif
