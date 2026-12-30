#include "../../shared/sprites_draw.h"
#include "../common/checks.h"
#include "../common/run.h"
#include <array>
#include <memory>
#include <string_view>
#include <vector>

constexpr std::int64_t count = 64'000;
constexpr std::int64_t frames = 1050;
constexpr std::int32_t width = 20, height = 12, tile_size = 8;

struct Sprite {
    std::int32_t x, y, vx, vy, timer;
    std::uint32_t color;
};

enum class Tile : std::uint8_t { Floor, Wall, Nest };
using Room = std::array<Tile, width * height>;

struct CloseScreen {
    void operator()(Screen *screen) const { sprites_close(screen); }
};
using ScreenPtr = std::unique_ptr<Screen, CloseScreen>;

constexpr std::string_view room_text =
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

// With checks the operators [] of the library stop at an index outside.
static Room read_room(std::string_view text) {
    Room room{};
    if (text.size() != room.size()) std::abort();
    for (std::size_t i = 0; i < text.size(); i++) {
        room[i] = text[i] == '#' ? Tile::Wall : text[i] == 'N' ? Tile::Nest : Tile::Floor;
    }
    return room;
}

static std::uint32_t next(std::uint32_t &rng) {
    rng ^= rng << 13;
    rng ^= rng >> 17;
    rng ^= rng << 5;
    return rng;
}

static std::vector<Sprite> first_state(std::int64_t bias) {
    std::vector<Sprite> sprites;
    sprites.reserve(count);
    std::uint32_t rng = to_u32(add(2463534242, bias));
    for (std::int64_t i = 0; i < count; i++) {
        std::int32_t x = 16 + static_cast<std::int32_t>(next(rng) % 128);
        std::int32_t y = 16 + static_cast<std::int32_t>(next(rng) % 64);
        sprites.push_back({
            .x = x,
            .y = y,
            .vx = add(i, bias) % 2 == 0 ? -1 : 1,
            .vy = add(i, bias) % 3 == 0 ? -1 : 1,
            .timer = static_cast<std::int32_t>(add(i, bias) % 16),
            .color = to_u32(add(0x204060, mul(i, 2654435761) & 0x00ffffff)),
        });
    }
    return sprites;
}

static bool is_wall(const Room &room, std::int32_t x, std::int32_t y) {
    if (x < 0 || y < 0) return true;
    std::int32_t column = x / tile_size, row = y / tile_size;
    if (column >= width || row >= height) return true;
    return room[row * width + column] == Tile::Wall;
}

static void update(Sprite &s, const Room &room) {
    std::int32_t x = add_i32(s.x, s.vx);
    if (is_wall(room, x, s.y)) s.vx = sub_i32(0, s.vx);
    else s.x = x;
    std::int32_t y = add_i32(s.y, s.vy);
    if (is_wall(room, s.x, y)) s.vy = sub_i32(0, s.vy);
    else s.y = y;
    if (s.timer > 0) {
        s.timer = sub_i32(s.timer, 1);
    } else {
        s.timer = 15;
        s.color ^= 0x00102030;
    }
}

static std::uint64_t step(std::vector<Sprite> &sprites, const Room &room, std::vector<Rect> &rects, Screen *screen) {
    for (Sprite &s : sprites) update(s, room);
    rects.clear();
    for (const Sprite &s : sprites) rects.push_back({.x = s.x, .y = s.y, .width = 1, .height = 1, .color = s.color});
    return sprites_draw(screen, rects.data(), static_cast<std::int64_t>(rects.size()));
}

static void put_state(const std::vector<Sprite> &sprites, const Screen *screen) {
    for (const Sprite &s : sprites) {
        bench_put_i64(s.x);
        bench_put_i64(s.y);
        bench_put_i64(s.vx);
        bench_put_i64(s.vy);
        bench_put_i64(s.timer);
        bench_put_i64(s.color);
    }
    bench_put_i64(sprites_hash(screen));
}

int main() {
    const Room room = read_room(room_text);
    ScreenPtr screen{sprites_open(width * tile_size, height * tile_size)};
    if (!screen) std::abort();
    std::vector<Rect> rects;
    rects.reserve(count);
    std::vector<Sprite> sprites = first_state(bench_bias());
    std::array<std::uint64_t, frames> results{};
    for (std::int64_t frame = 0; frame < frames; frame++) {
        bench_start(frame);
        results[frame] = step(sprites, room, rects, screen.get());
        std::int32_t due = bench_stop();
        if (due == 0) continue;
        for (std::int64_t r = frame + 1 - due; r <= frame; r++) bench_put_i64(static_cast<std::int64_t>(results[r]));
        put_state(sprites, screen.get());
    }
    bench_finish();
}
