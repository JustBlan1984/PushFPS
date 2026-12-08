"""Build Veyra's FFmpeg 9.1 overlay on the matching pinned vcpkg port."""
import json
import shutil
import subprocess
import sys
from pathlib import Path

source, registry, overlay = map(Path, sys.argv[1:])
port_commit = "e847a87ca2cf996c461f2c9d58f7ed0c53872649"
subprocess.run(["git", "-C", str(registry), "fetch", "--depth=1", "origin", port_commit], check=True)
subprocess.run(["git", "-C", str(registry), "checkout", port_commit, "--", "ports/ffmpeg"], check=True)
dest = overlay / "ffmpeg"
shutil.copytree(registry / "ports/ffmpeg", dest)
if json.loads((dest / "vcpkg.json").read_text())["version"] != "9.1":
    raise ValueError("Expected the pinned FFmpeg 9.1 port")

patches = [source / "scripts/ffmpeg/ps5-h264-slices.patch",
           Path(__file__).with_name("deinterlace-9.1.patch")]
port = dest / "portfile.cmake"
recipe = port.read_text(encoding="utf-8")
anchor = "    PATCHES\n"
if recipe.count(anchor) != 1:
    raise ValueError("Unexpected FFmpeg port layout")
for patch in patches:
    shutil.copyfile(patch, dest / patch.name)
recipe = recipe.replace(anchor, anchor + "".join(f"        {p.name}\n" for p in patches))
flag='set(OPTIONS "--enable-pic --disable-doc --enable-runtime-cpudetect --disable-autodetect")'
if recipe.count(flag) != 1:
    raise ValueError("Unexpected FFmpeg options")
recipe = recipe.replace(flag, flag + '\nstring(APPEND OPTIONS " --disable-encoders --disable-muxers --disable-network")')
port.write_text(recipe,encoding="utf-8",newline="\n")
