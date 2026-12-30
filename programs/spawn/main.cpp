#include "../common/run.h"
#include "pool.hpp"
#include <array>
#include <utility>

constexpr std::int64_t count = 160'000;
constexpr std::int64_t batch = count / 4;
constexpr std::int64_t frames = 1050;
constexpr float dt = 0.016f;

struct Entity {
    float x, y, vx, vy;
    std::int64_t hp;
};

struct Removed {
    std::int64_t hp = 0;
    double pos = 0.0;
};

struct World {
    Pool<Entity> pool{count};
    std::vector<Handle> handles = std::vector<Handle>(count);
    std::vector<std::int64_t> order = std::vector<std::int64_t>(count);
    std::vector<std::int64_t> turn = std::vector<std::int64_t>(batch);
};

// With checks the operator [] of the library stops at an index outside.
static void shuffle(std::vector<std::int64_t> &list, std::int64_t &rng) {
    for (std::size_t s = list.size() - 1; s > 0; s--) {
        rng = add(mul(rng, 1103515245), 12345) % 2147483647;
        std::swap(list[s], list[rng % add(s, 1)]);
    }
}

static void first_state(World &w, std::int64_t bias) {
    for (std::int64_t i = 0; i < count; i++) {
        float f = static_cast<float>(add(add(mul(i, 13) % 1000, 1), bias)) * 0.04f;
        w.handles[i] = w.pool.insert({
            .x = f,
            .y = f * 0.5f,
            .vx = static_cast<float>(add(add(i % 9, -4), bias)) * 0.1f,
            .vy = static_cast<float>(add(add(i % 7, -3), bias)) * 0.1f,
            .hp = add(add(i % 50, 10), bias),
        });
        w.order[i] = i;
    }
    for (std::int64_t k = 0; k < batch; k++) w.turn[k] = k;
    std::int64_t rng = add(987654321, bias);
    shuffle(w.order, rng);
    shuffle(w.turn, rng);
}

static Removed step(World &w, std::int64_t n) {
    std::int64_t offset = mul(n, batch) % count;
    Removed removed;
    for (std::int64_t k = 0; k < batch; k++) {
        std::int64_t i = w.order[add(offset, k) % count];
        if (auto e = w.pool.remove(w.handles[i])) {
            removed.hp = add(removed.hp, e->hp);
            removed.pos += static_cast<double>(e->x + e->y);
        }
    }

    std::int64_t base = add(removed.hp % 100, 10);
    for (std::int64_t k = 0; k < batch; k++) {
        std::int64_t i = w.order[add(offset, w.turn[k]) % count];
        float f = static_cast<float>(add(i, n) % 1000) * 0.05f;
        w.handles[i] = w.pool.insert({.x = f, .y = f * 0.5f, .vx = 0.25f, .vy = -0.125f, .hp = add(base, k % 17)});
    }

    w.pool.for_each([](Entity &e) {
        e.x += e.vx * dt;
        e.y += e.vy * dt;
        e.hp = add(e.hp, 1);
    });
    return removed;
}

static void put_state(World &w) {
    for (Handle h : w.handles) {
        if (const Entity *e = w.pool.find(h)) {
            bench_put_f32(e->x);
            bench_put_f32(e->y);
            bench_put_f32(e->vx);
            bench_put_f32(e->vy);
            bench_put_i64(e->hp);
        }
    }
}

int main() {
    World w;
    std::array<Removed, frames> results{};
    first_state(w, bench_bias());
    for (std::int64_t frame = 0; frame < frames; frame++) {
        bench_start(frame);
        results[frame] = step(w, frame);
        std::int32_t due = bench_stop();
        if (due == 0) continue;
        for (std::int64_t r = frame + 1 - due; r <= frame; r++) {
            bench_put_i64(results[r].hp);
            bench_put_f64(results[r].pos);
        }
        put_state(w);
    }
    bench_finish();
}
