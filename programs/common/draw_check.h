// For run_check.c with the workload sprites. The program calls these functions in place of
// those of shared/sprites_draw.c, which draw_check.o has under other names. They pass each
// call on, and see to it that the program has one screen and draws once in each frame,
// between bench_start and bench_stop. Then the list and all pixels are compared with
// those of the reference program.
#define sprites_open real_open
#define sprites_draw real_draw
#define sprites_hash real_hash
#define sprites_copy real_copy
#define sprites_close real_close
#include REFERENCE
#undef sprites_open
#undef sprites_draw
#undef sprites_hash
#undef sprites_copy
#undef sprites_close

enum { PIXELS = WIDTH * TILE * HEIGHT * TILE };
static struct Screen *program_screen;
static struct Rect drawn[COUNT];
static int draws, running;
static void fail(const char *what);

struct Screen *sprites_open(int32_t width, int32_t height) {
    if (program_screen || running) fail("the screen was opened again, or in a frame");
    if (width != WIDTH * TILE || height != HEIGHT * TILE) fail("a screen of another size");
    program_screen = real_open(width, height);
    if (!program_screen) fail("no screen");
    return program_screen;
}

uint64_t sprites_draw(struct Screen *s, const struct Rect *list, int64_t count) {
    if (!running) fail("something was drawn outside a frame");
    if (draws++ != 0) fail("a second call that draws in one frame");
    if (!s || s != program_screen) fail("another screen");
    if (count != COUNT) fail("a list of another length");
    memcpy(drawn, list, sizeof drawn);
    return real_draw(s, list, count);
}

uint32_t sprites_hash(const struct Screen *s) {
    if (!s || s != program_screen) fail("another screen");
    return real_hash(s);
}

void sprites_close(struct Screen *s) {
    if (!s || s != program_screen || running) fail("another screen was closed, or one in a frame");
    program_screen = NULL;
    real_close(s);
}

// After a frame of both programs.
static void compare_drawing(void) {
    static uint32_t pixels[PIXELS], expected_pixels[PIXELS];
    if (draws != 1) fail("nothing was drawn");
    draws = 0;
    for (int64_t i = 0; i < COUNT; i++) {
        struct Rect a = drawn[i], b = rects[i];
        if (a.x != b.x || a.y != b.y || a.width != b.width || a.height != b.height || a.color != b.color) {
            printf("rectangle %" PRId64 ": ", i);
            fail("the list differs");
        }
    }
    if (!program_screen) fail("the screen was closed");
    real_copy(program_screen, pixels);
    real_copy(screen, expected_pixels);
    if (memcmp(pixels, expected_pixels, sizeof pixels)) fail("the screen differs");
}
