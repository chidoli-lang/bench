#include "sprites_draw.h"
#include <stdlib.h>
#include <string.h>

// For the correctness run only: built with -DSPRITES_RECORD, each call first
// writes the list as it came to the file that the variable SPRITES_RECORD names:
// the count in 8 bytes, then 20 bytes for each rectangle in the order of the
// list. The measured object file has no such code.
// Counted as: nothing
#ifdef SPRITES_RECORD
#include <stdio.h>
static void record(const struct Rect *rects, int64_t count) {
    static FILE *file;
    if (!file) {
        const char *name = getenv("SPRITES_RECORD");
        file = name ? fopen(name, "wb") : NULL;
    }
    _Static_assert(sizeof *rects == 20, "no padding");
    // The count of the workload, so that a wrong one never reads beyond the list.
    if (!file || count != 64000 || fwrite(&count, sizeof count, 1, file) != 1 ||
        fwrite(rects, sizeof *rects, (size_t)count, file) != (size_t)count || fflush(file)) {
        fputs("the list of rectangles cannot be recorded\n", stderr);
        exit(1);
    }
}
#endif
// Counted as: shared

struct Screen {
    int32_t width, height;
    uint32_t *pixels;
};

struct Screen *sprites_open(int32_t width, int32_t height) {
    if (width <= 0 || height <= 0 || width > INT32_MAX / height) return NULL;
    struct Screen *s = malloc(sizeof *s);
    if (!s) return NULL;
    s->width = width;
    s->height = height;
    s->pixels = calloc((size_t)width * (size_t)height, sizeof(uint32_t));
    if (!s->pixels) {
        free(s);
        return NULL;
    }
    return s;
}

uint64_t sprites_draw(struct Screen *screen, const struct Rect *rects, int64_t count) {
    // Counted as: nothing
#ifdef SPRITES_RECORD
    record(rects, count);
#endif
    // Counted as: shared
    uint64_t sum = 0;
    for (int64_t i = 0; i < count; i++) {
        struct Rect r = rects[i];
        sum += (uint64_t)r.color * (uint64_t)(256 * (int64_t)r.y + r.x + 1);
        for (int64_t y = r.y; y < (int64_t)r.y + r.height; y++) {
            for (int64_t x = r.x; x < (int64_t)r.x + r.width; x++) {
                if (x >= 0 && y >= 0 && x < screen->width && y < screen->height) {
                    screen->pixels[y * screen->width + x] = r.color;
                }
            }
        }
    }
    return sum;
}

uint32_t sprites_hash(const struct Screen *screen) {
    uint32_t h = 2166136261u;
    for (int32_t i = 0; i < screen->width * screen->height; i++) {
        h = (h ^ screen->pixels[i]) * 16777619u;
    }
    return h;
}

// Counted as: nothing
void sprites_copy(const struct Screen *screen, uint32_t *pixels) {
    memcpy(pixels, screen->pixels, (size_t)screen->width * (size_t)screen->height * sizeof *pixels);
}

// Counted as: shared
void sprites_close(struct Screen *screen) {
    free(screen->pixels);
    free(screen);
}
