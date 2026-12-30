#include "../common/run.h"
#include "lanes.h"
#include <array>
#include <cstddef>
#include <cstdint>
#include <vector>

constexpr std::size_t count = 500'003;
constexpr std::int64_t frames = 1050;
constexpr float dt = 0.016f;

struct Post {
    float x, y, r;
};
constexpr std::array<Post, 2> posts{{{4, 2, 3}, {12, 6, 4}}};

struct Particles {
    std::vector<float> x, y, vx, vy;

    explicit Particles(std::size_t n) : x(n), y(n), vx(n), vy(n) {}
    std::size_t size() const { return x.size(); }
};

static f32x8 load(const std::vector<float> &v, std::size_t i) {
    return load8(v.data(), static_cast<std::int64_t>(i), static_cast<std::int64_t>(v.size()));
}
static void store(std::vector<float> &v, std::size_t i, f32x8 lanes) {
    store8(v.data(), static_cast<std::int64_t>(i), static_cast<std::int64_t>(v.size()), lanes);
}

static float draw(std::int64_t &rng, std::int64_t m) {
    rng = add(mul(rng, 1103515245), 12345) % 2147483647;
    return static_cast<float>(rng % m) * 0.0009765625f;
}

// With checks the operator [] of the library stops at an index outside.
static Particles first_state(std::int64_t bias) {
    Particles ps(count);
    std::int64_t rng = add(246813579, bias);
    for (std::size_t i = 0; i < ps.size(); i++) {
        ps.x[i] = draw(rng, 16384);
        ps.y[i] = draw(rng, 8192);
        ps.vx[i] = draw(rng, 4096) + 0.25f;
        ps.vy[i] = draw(rng, 1024) + 0.25f;
    }
    return ps;
}

static bool touches(const Post &post, float x, float y) {
    float dx = x - post.x, dy = y - post.y;
    return dx * dx + dy * dy < post.r * post.r;
}

static mask8 touches(const Post &post, f32x8 x, f32x8 y) {
    f32x8 dx = x - filled(post.x), dy = y - filled(post.y);
    return dx * dx + dy * dy < filled(post.r * post.r);
}

static void step(Particles &ps) {
    std::size_t i = 0;
    for (; i + LANES <= ps.size(); i += LANES) {
        f32x8 vx = load(ps.vx, i), vy = load(ps.vy, i);
        f32x8 x = load(ps.x, i) + vx * filled(dt), y = load(ps.y, i) + vy * filled(dt);
        mask8 hit{};
        for (const Post &post : posts) hit |= touches(post, x, y);
        store(ps.x, i, x);
        store(ps.y, i, y);
        store(ps.vx, i, hit ? -vx : vx);
        store(ps.vy, i, hit ? -vy : vy);
    }
    for (; i < ps.size(); i++) {
        ps.x[i] += ps.vx[i] * dt;
        ps.y[i] += ps.vy[i] * dt;
        bool hit = false;
        for (const Post &post : posts) hit |= touches(post, ps.x[i], ps.y[i]);
        if (hit) {
            ps.vx[i] = -ps.vx[i];
            ps.vy[i] = -ps.vy[i];
        }
    }
}

static void put_state(const Particles &ps) {
    for (std::size_t i = 0; i < ps.size(); i++) {
        bench_put_f32(ps.x[i]);
        bench_put_f32(ps.y[i]);
        bench_put_f32(ps.vx[i]);
        bench_put_f32(ps.vy[i]);
    }
}

int main() {
    Particles ps = first_state(bench_bias());
    for (std::int64_t frame = 0; frame < frames; frame++) {
        bench_start(frame);
        step(ps);
        if (bench_stop()) put_state(ps);
    }
    bench_finish();
}
