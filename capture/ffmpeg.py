"""Refresh Veyra's FFmpeg overlay using the verified n9.0.3 commit."""
import hashlib
import subprocess
import sys
import tempfile
import urllib.request
from pathlib import Path

source, vcpkg, overlay = map(Path, sys.argv[1:])
commit = "76c070aa057b590b75343e848f8b98b03c496572"
version = "9.0.3"
with tempfile.TemporaryDirectory() as tmp:
    repo = Path(tmp) / "ffmpeg"
    subprocess.run(["git", "init", "-q", str(repo)], check=True)
    def git(*args, check=True):
        return subprocess.run(["git", "-C", str(repo), *args], check=check)
    git("fetch", "--depth=1", "https://github.com/FFmpeg/FFmpeg.git", "refs/tags/n"+version)
    git("checkout", "-q", "--detach", "FETCH_HEAD")
    head = subprocess.check_output(["git", "-C", str(repo),"rev-parse","HEAD"], text=True).strip()
    if head != commit:
        raise ValueError("Unexpected FFmpeg tag")
    url = f"https://github.com/ffmpeg/ffmpeg/archive/{commit}.tar.gz"
    with urllib.request.urlopen(url, timeout=120) as response:
        digest = hashlib.file_digest(response, "sha512").hexdigest()
    recipe = (source/"scripts/ci/make-ffmpeg-overlay.py").read_text(encoding="utf-8")
    targets = [
        ("FFMPEG_VERSION = '9.0.2'", f"FFMPEG_VERSION = '{version}'"),
        ("21bf3fbcdfd2f41ea6edeab40433fecfe362b09ecaa177a652471b54f9357011b4f74dab18245ab1c26f1a473b94205490baecb42289afd2effd603cd0b22b59", digest),
    ]
    for old, new in targets:
        if recipe.count(old) != 1:
            raise ValueError("Unexpected upstream recipe")
        recipe = recipe.replace(old, new)
    tool = Path(tmp)/"make-overlay.py"
    tool.write_text(recipe, encoding="utf-8")
    subprocess.run([sys.executable,str(tool),str(vcpkg),str(source),str(overlay)],check=True)
    # FFmpeg 9.0.3 moved ff_sws_chroma_pos outside CONFIG_UNSTABLE.
    # Only the graph.c Vulkan guard from vcpkg patch 0052 is still needed.
    guard = overlay/"ffmpeg/0052-fix-disable-unstable-swscale-link.patch"
    patch_data = guard.read_text(encoding="utf-8")
    graph_hunk = "diff --git a/libswscale/graph.c b/libswscale/graph.c"
    fmt = (repo/"libswscale/format.c").read_text(encoding="utf-8")
    chroma = fmt.index("void ff_sws_chroma_pos(")
    decode = fmt.index("int ff_sws_decode_colors(")
    if "#if CONFIG_UNSTABLE" not in fmt[chroma:decode] or patch_data.count(graph_hunk) != 1:
        raise ValueError("Unexpected swscale patch layout")
    guard.write_text(graph_hunk + patch_data.split(graph_hunk)[1],encoding="utf-8",newline="\n")
    git("apply","--check",str(guard.resolve()))
    port = overlay/"ffmpeg/portfile.cmake"
    data = port.read_text(encoding="utf-8").replace('REF "n${VERSION}"','REF "'+commit+'"')
    for patch in ("ps5-h264-slices.patch","deinterlace-d3d12-async.patch","d3d12va-reference-only-pool.patch"):
        path = str((overlay/"ffmpeg"/patch).resolve())
        if git("apply","--check",path,check=False).returncode == 0:
            git("apply",path)
        else:
            git("apply","--reverse","--check",path)
            data = data.replace("        "+patch+"\n","")
    port.write_text(data, encoding="utf-8", newline="\n")
