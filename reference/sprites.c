#include "../shared/sprites_draw.h"
#include "reference.h"

enum { COUNT = 64000, WIDTH = 20, HEIGHT = 12, TILE = 8 };
struct Sprite { int32_t x, y, vx, vy, timer; uint32_t color; };
static struct Sprite sprites[COUNT];
static struct Rect rects[COUNT];
static struct Screen *screen;
static const char room[] =
    "####################"
    "#..................#"
    "#.N..............N.#"
    "#..................#"
    "#....####..####....#"
    "#....#........#....#"
    "#....#........#....#"
    "#....####..####....#"
    "#..................#"
    "#.N..............N.#"
    "#..................#"
    "####################";

static uint32_t next(uint32_t *rng) {
    *rng ^= *rng << 13;
    *rng ^= *rng >> 17;
    *rng ^= *rng << 5;
    return *rng;
}

static void setup(void) {
    int64_t bias = bench_bias();
    screen = sprites_open(WIDTH * TILE, HEIGHT * TILE);
    if (!screen) exit(1);
    uint32_t rng = (uint32_t)(2463534242 + bias);
    for (int64_t i = 0; i < COUNT; i++) {
        struct Sprite *s = &sprites[i];
        s->x = 16 + (int32_t)(next(&rng) % 128);
        s->y = 16 + (int32_t)(next(&rng) % 64);
        s->vx = (i + bias) % 2 == 0 ? -1 : 1;
        s->vy = (i + bias) % 3 == 0 ? -1 : 1;
        s->timer = (int32_t)((i + bias) % 16);
        s->color = (uint32_t)(0x204060 + ((i * 2654435761) & 0x00ffffff));
    }
}

static int wall(int32_t x, int32_t y) {
    if (x < 0 || y < 0 || x / TILE >= WIDTH || y / TILE >= HEIGHT) return 1;
    return room[y / TILE * WIDTH + x / TILE] == '#';
}

static void frame(int64_t number) {
    (void)number;
    for (int64_t i = 0; i < COUNT; i++) {
        struct Sprite *s = &sprites[i];
        if (wall(s->x + s->vx, s->y)) s->vx = -s->vx;
        else s->x += s->vx;
        if (wall(s->x, s->y + s->vy)) s->vy = -s->vy;
        else s->y += s->vy;
        if (s->timer > 0) {
            s->timer -= 1;
        } else {
            s->timer = 15;
            s->color ^= UINT32_C(0x00102030);
        }
        rects[i] = (struct Rect){s->x, s->y, 1, 1, s->color};
    }
    if (items) {
        for (int64_t i = 0; i < COUNT; i++) {
            put_item(rects[i].x);
            put_item(rects[i].y);
            put_item(rects[i].width);
            put_item(rects[i].height);
            put_item(rects[i].color);
        }
    }
    put_u64(sprites_draw(screen, rects, COUNT));
    if (items) {
        static uint32_t pixels[WIDTH * TILE * HEIGHT * TILE];
        sprites_copy(screen, pixels);
        for (int64_t i = 0; i < WIDTH * TILE * HEIGHT * TILE; i++) put_item(pixels[i]);
    }
}

static void state(void) {
    for (int64_t i = 0; i < COUNT; i++) {
        put_i64(sprites[i].x);
        put_i64(sprites[i].y);
        put_i64(sprites[i].vx);
        put_i64(sprites[i].vy);
        put_i64(sprites[i].timer);
        put_i64(sprites[i].color);
    }
    put_i64(sprites_hash(screen));
}
