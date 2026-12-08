from pathlib import Path

root = Path("study")
root.mkdir(exist_ok=True)
source = Path("pinned/include/veyra/pipeline/PictureCompare.h").read_text(encoding="utf-8")
(root / "Baseline.h").write_text(source, encoding="utf-8")

def variant(name, text):
    (root / (name + ".h")).write_text(text.replace("namespace veyra::pipeline", "namespace candidate::pipeline"), encoding="utf-8")

first = source.index("        for (unsigned p = 0; p < count; ++p)",source.index("uint8_t* ref = reference_.data();",source.index("void copyReference")))
last = source.index("        valid_ = true;",first)
variant("PlaneCopy",source[:first] + """        for (unsigned p = 0; p < count; ++p) {
            const auto& plane = planes[p];
            if (!plane.rows || !plane.rowBytes) continue;
            if (plane.pitch == plane.rowBytes) {
                const size_t length = plane.rows * plane.rowBytes;
                std::memcpy(ref, plane.data, length);
                ref += length;
            } else {
                for (unsigned y = 0; y < plane.rows; ++y, ref += plane.rowBytes)
                    std::memcpy(ref, plane.data + y * plane.pitch, plane.rowBytes);
            }
        }
""" + source[last:])

first = source.index("            const __m256i x0",source.index("static void compareWordsAvx2"))
last = source.index("            const __m256i m =",first)
original = source[first:last].splitlines(keepends=True)
loads = [x for x in original if "_mm256_loadu_si256" in x]
diffs = [x for x in original if "_mm256_subs_epu16" in x]
assert len(loads) == 8 and len(diffs) == 4
variant("EqualBlock",source[:first] + "".join(loads) + """            const auto diff01 = _mm256_or_si256(_mm256_xor_si256(x0,y0), _mm256_xor_si256(x1,y1));
            const auto diff23 = _mm256_or_si256(_mm256_xor_si256(x2,y2), _mm256_xor_si256(x3,y3));
            const auto changed = _mm256_or_si256(diff01,diff23);
            if (_mm256_testz_si256(changed,changed)) continue;
""" + "".join(diffs) + source[last:])
