#include "../common/checks.h"
#include "../common/run.h"
#include <cstddef>
#include <cstdint>
#include <vector>

constexpr std::size_t count = 1'000'000;
constexpr std::int64_t frames = 1050;
constexpr float dt = 0.016f;

struct Particles {
    std::vector<float> px, py, vx, vy, mass;
    std::vector<std::uint8_t> kind;
    std::vector<std::int64_t> tag;

    explicit Particles(std::size_t n) : px(n), py(n), vx(n), vy(n), mass(n), kind(n), tag(n) {}
    std::size_t size() const { return px.size(); }
};

// With checks the operator [] of the library stops at an index outside.
static Particles first_state(std::int64_t bias) {
    Particles ps(count);
    for (std::size_t k = 0; k < ps.size(); k++) {
        auto i = static_cast<std::int64_t>(k);
        ps.px[k] = static_cast<float>(add(i, bias)) * 0.25f;
        ps.py[k] = static_cast<float>(add(i, bias)) * 0.125f;
        ps.vx[k] = static_cast<float>(add(i % 1024, bias)) * 0.5f + 0.1f;
        ps.vy[k] = static_cast<float>(add(i % 512, bias)) * 0.25f + 1.0f;
        ps.mass[k] = 1.0f;
        ps.kind[k] = static_cast<std::uint8_t>(i % 4);
        ps.tag[k] = i;
    }
    return ps;
}

static void step(Particles &ps) {
    for (std::size_t i = 0; i < ps.size(); i++) {
        ps.px[i] += ps.vx[i] * dt;
        ps.py[i] += ps.vy[i] * dt;
    }
}

static void put_state(const Particles &ps) {
    for (std::size_t i = 0; i < ps.size(); i++) {
        bench_put_f32(ps.px[i]);
        bench_put_f32(ps.py[i]);
        bench_put_f32(ps.vx[i]);
        bench_put_f32(ps.vy[i]);
        bench_put_f32(ps.mass[i]);
        bench_put_i64(ps.kind[i]);
        bench_put_i64(ps.tag[i]);
    }
}

int main() {
    Particles ps = first_state(bench_bias());
    for (std::int64_t frame = 0; frame < frames; frame++) {
        std::int64_t start = bench_clock();
        step(ps);
        std::int64_t end = bench_clock();
        if (bench_frame(frame, end - start)) put_state(ps);
    }
    bench_end();
}
