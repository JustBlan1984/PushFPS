#include "Baseline.h"
#if defined(STUDY_PLANE_COPY)
#include "PlaneCopy.h"
#else
#include "EqualBlock.h"
#endif
#include <array>
#include <chrono>
#include <cstdio>
#include <stdexcept>
#include <string>
#include <vector>

struct Sample {
    std::vector<uint16_t> storage;
    size_t stride;
    unsigned width, height;
    template<class Plane> auto planes() const {
        const auto* bytes = reinterpret_cast<const uint8_t*>(storage.data());
        return std::array<Plane, 2>{{
            {bytes, stride * 2, width * 2u, height},
            {bytes + stride * height * 2, stride * 2, width * 2u, height / 2}
        }};
    }
};
struct Result { uint64_t id, over; unsigned max8, maxDelta; bool repeat, commit;
    bool operator==(const Result&) const = default;
};
template<class Ref, class Plane, class Kind>
Result observe(Ref& ref, const Sample& frame) {
    auto planes = frame.planes<Plane>();
    auto r = ref.observe(planes.data(), 2, Kind::Words, Ref::bandFor(10, 6), true);
    if (r.commit) ref.commit(planes.data(), 2);
    return {r.id, r.over, r.max8, r.maxDelta, r.repeat, r.commit};
}
using B = veyra::pipeline::PictureReference;
using C = candidate::pipeline::PictureReference;
auto before(B& r, const Sample& s) {return observe<B, veyra::pipeline::PicturePlane, veyra::pipeline::PictureComponents>(r,s);}
auto after(C& r, const Sample& s) {return observe<C, candidate::pipeline::PicturePlane, candidate::pipeline::PictureComponents>(r,s);}
enum class Pattern { Exact, Noisy, Motion, NearThreshold, LateChange };
std::vector<Sample> inputs(unsigned width, unsigned height, unsigned padding, Pattern pattern) {
    std::vector<Sample> samples;
    const size_t stride = width + padding, size = stride * (height + height / 2);
    for (unsigned i = 0; i < 4; ++i) {
        Sample s{std::vector<uint16_t>(size, 256u << 6),stride,width,height};
        if (pattern == Pattern::Motion || pattern == Pattern::Noisy) {
            for (unsigned y = 0; y < height + height / 2; ++y) {
                for (unsigned x = 0; x < width; ++x) {
                    const unsigned noise = (pattern == Pattern::Noisy && i % 2 && (x+y)%6 == 0) ? 1u : 0u;
                    s.storage[y*stride+x] = uint16_t((128 + ((x * 13 + y * 5 + (i / 2) * 33) % 680) + noise) << 6);
                }
            }
        } else if (pattern == Pattern::NearThreshold || pattern == Pattern::LateChange) {
            const size_t count = B::toleranceFor(size_t(width) * (height + height/2)) + i;
            for (size_t n=0; n<count; ++n) {
                const size_t pixel = pattern == Pattern::LateChange ? size_t(width) * (height + height/2) - 1 - n : n;
                s.storage[(pixel/width)*stride + pixel%width] += 2048;
            }
        }
        samples.push_back(std::move(s));
    }
    return samples;
}
template<class Ref, class F>
double trial(const std::vector<Sample>& stream, F fn, uint64_t& sum) {
    Ref ref;
    fn(ref,stream.front());
    const auto start = std::chrono::steady_clock::now();
    for (unsigned i=0; i<80; ++i) {
        const auto r=fn(ref,stream[i%stream.size()]);
        sum += r.id + r.over + r.max8 + r.maxDelta + r.repeat + r.commit;
    }
    return std::chrono::duration<double,std::micro>(std::chrono::steady_clock::now()-start).count()/80;
}
int main() {
    unsigned checked = 0;
    for (unsigned width : {62u,2560u}) for (unsigned pad : {0u, 8u}) {
        for (auto pattern : {Pattern::Exact,Pattern::Noisy,Pattern::Motion,Pattern::NearThreshold,Pattern::LateChange}) {
            auto data = inputs(width, width==62 ? 34 : 1440, pad, pattern);
            B b; C c;
            for (unsigned i=0;i<12;++i) {
                if (i==7) {b.reset();c.reset();}
                if (!(before(b,data[i%4])==after(c,data[i%4]))) throw std::runtime_error("Frame classification mismatch");
                ++checked;
            }
        }
    }
    std::printf("MATCHED %u frame results\n",checked);
    for (auto [name,pattern] : {std::pair{"identical",Pattern::Exact},{"game",Pattern::Motion},{"noisy_game",Pattern::Noisy},{"late_change",Pattern::LateChange}}) {
        auto data=inputs(2560,1440,0,pattern);
        std::array<double,9> base{}, candidate{};
        uint64_t bsum=0,csum=0;
        for (unsigned i=0;i<base.size();++i) {
            if (i%2) {candidate[i]=trial<C>(data,after,csum);base[i]=trial<B>(data,before,bsum);}
            else {base[i]=trial<B>(data,before,bsum);candidate[i]=trial<C>(data,after,csum);}
        }
        if (bsum!=csum) throw std::runtime_error("Timed checksums differ");
        std::sort(base.begin(),base.end());std::sort(candidate.begin(),candidate.end());
        std::printf("BENCH %s baseline_us=%.2f candidate_us=%.2f checksum=%llu\n",name,base[4],candidate[4],static_cast<unsigned long long>(bsum));
    }
}
