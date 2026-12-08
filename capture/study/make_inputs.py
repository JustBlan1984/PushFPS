from pathlib import Path

source = Path("pinned/include/veyra/pipeline/PictureCompare.h").read_text(encoding="utf-8")
out = Path("study")
out.mkdir(exist_ok=True)
(out / "Baseline.h").write_text(source, encoding="utf-8")

start = "            for (unsigned p = 0; p < count && r.over < decided; ++p)\n"
end = "            r.max8 = band ?"
assert source.count(start) == 1 and source.count(end) == 1
candidate = source.replace(start, start.rstrip() + """ {
                const auto& plane = planes[p];
                if (kind == PictureComponents::Words && plane.rows && plane.rowBytes && plane.pitch == plane.rowBytes) {
                    const size_t bytes = plane.rowBytes * plane.rows;
                    if (std::memcmp(plane.data, ref, bytes) == 0) {
                        ref += bytes;
                        continue;
                    }
                }
""").replace(end, "            }\n" + end)
(out / "Candidate.h").write_text(candidate.replace("namespace veyra::pipeline", "namespace candidate::pipeline"), encoding="utf-8")
