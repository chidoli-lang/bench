#include "../../shared/sprites_draw.h"
#include "../common/run.h"
#include "rects.h"
#include <stdbool.h>

enum { COUNT = 64000, FRAMES = 1050, WIDTH = 20, HEIGHT = 12, TILE = 8 };

struct Sprite {
    int32_t x, y, vx, vy, timer;
    uint32_t color;
};

enum Tile { FLOOR, WALL, NEST };
struct Room {
    uint8_t tiles[WIDTH * HEIGHT]; // enum Tile
};

static const char room_text[] =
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

static struct Room read_room(const char *text, int64_t length) {
    struct Room room;
    if (length != WIDTH * HEIGHT) abort();
    for (int64_t i = 0; i < length; i++) {
        char c = text[at(i, length)];
        room.tiles[at(i, WIDTH * HEIGHT)] = c == '#' ? WALL : c == 'N' ? NEST : FLOOR;
    }
    return room;
}

static uint32_t next(uint32_t *rng) {
    *rng ^= *rng << 13;
    *rng ^= *rng >> 17;
    *rng ^= *rng << 5;
    return *rng;
}

static struct Sprite *first_state(int64_t bias) {
    struct Sprite *sprites = calloc(COUNT, sizeof *sprites);
    if (!sprites) abort();
    uint32_t rng = to_u32(add(2463534242, bias));
    for (int64_t i = 0; i < COUNT; i++) {
        struct Sprite *s = &sprites[at(i, COUNT)];
        s->x = 16 + (int32_t)(next(&rng) % 128);
        s->y = 16 + (int32_t)(next(&rng) % 64);
        s->vx = add(i, bias) % 2 == 0 ? -1 : 1;
        s->vy = add(i, bias) % 3 == 0 ? -1 : 1;
        s->timer = (int32_t)(add(i, bias) % 16);
        s->color = to_u32(add(0x204060, mul(i, 2654435761) & 0x00ffffff));
    }
    return sprites;
}

static bool is_wall(const struct Room *room, int32_t x, int32_t y) {
    if (x < 0 || y < 0) return true;
    int32_t column = x / TILE, row = y / TILE;
    if (column >= WIDTH || row >= HEIGHT) return true;
    return room->tiles[at(row * WIDTH + column, WIDTH * HEIGHT)] == WALL;
}

static void update(struct Sprite *s, const struct Room *room) {
    int32_t x = add_i32(s->x, s->vx);
    if (is_wall(room, x, s->y)) s->vx = sub_i32(0, s->vx);
    else s->x = x;
    int32_t y = add_i32(s->y, s->vy);
    if (is_wall(room, s->x, y)) s->vy = sub_i32(0, s->vy);
    else s->y = y;
    if (s->timer > 0) {
        s->timer = sub_i32(s->timer, 1);
    } else {
        s->timer = 15;
        s->color ^= 0x00102030;
    }
}

static uint64_t step(struct Sprite *sprites, const struct Room *room, struct Rects *rects, struct Screen *screen) {
    for (int64_t i = 0; i < COUNT; i++) update(&sprites[at(i, COUNT)], room);
    rects_clear(rects);
    for (int64_t i = 0; i < COUNT; i++) {
        const struct Sprite *s = &sprites[at(i, COUNT)];
        rects_append(rects, (struct Rect){.x = s->x, .y = s->y, .width = 1, .height = 1, .color = s->color});
    }
    return sprites_draw(screen, rects->items, rects->count);
}

static void put_state(const struct Sprite *sprites, const struct Screen *screen) {
    for (int64_t i = 0; i < COUNT; i++) {
        const struct Sprite *s = &sprites[at(i, COUNT)];
        bench_put_i64(s->x);
        bench_put_i64(s->y);
        bench_put_i64(s->vx);
        bench_put_i64(s->vy);
        bench_put_i64(s->timer);
        bench_put_i64(s->color);
    }
    bench_put_i64(sprites_hash(screen));
}

int main(void) {
    static uint64_t results[FRAMES];
    struct Room room = read_room(room_text, sizeof room_text - 1);
    struct Screen *screen = sprites_open(WIDTH * TILE, HEIGHT * TILE);
    if (!screen) abort();
    struct Rects rects = rects_new(COUNT);
    struct Sprite *sprites = first_state(bench_bias());
    for (int64_t frame = 0; frame < FRAMES; frame++) {
        bench_start(frame);
        results[at(frame, FRAMES)] = step(sprites, &room, &rects, screen);
        int32_t due = bench_stop();
        if (due == 0) continue;
        for (int64_t r = frame + 1 - due; r <= frame; r++) bench_put_i64((int64_t)results[at(r, FRAMES)]);
        put_state(sprites, screen);
    }
    bench_finish();
    free(sprites);
    free(rects.items);
    sprites_close(screen);
}
