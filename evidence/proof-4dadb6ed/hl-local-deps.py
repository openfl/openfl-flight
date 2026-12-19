from pathlib import Path
import re
import subprocess
import shutil

root = Path("/tmp/integration-hashlink")
output = Path(__file__).resolve().parent / "lime-unit/native-libs"
output.mkdir(parents=True, exist_ok=True)
cmake = (root / "libs/fmt/CMakeLists.txt").read_text()
for folder, soname in (("turbojpeg", "libturbojpeg.so.0"), ("vorbis", "libvorbisfile.so.3")):
    include = root / "include" / folder
    if folder == "vorbis":
        copied = output / "vorbis-source"
        shutil.copytree(include, copied, dirs_exist_ok=True)
        include = copied
        header = include / "ogg/config_types.h"
        header.write_text(header.read_text().replace("#if defined(__ORBIS__)", "#if defined(__linux__) || defined(__ORBIS__)"))
    names = re.findall(r"\$\{INCLUDES_BASE_DIR\}/" + folder + r"/([\w.-]+\.c)", cmake)
    if folder == "turbojpeg":
        names = ["jsimd_none.c" if name == "jsimd.c" else name for name in names]
    command = ["cc", "-O2", "-fPIC", "-shared", f"-Wl,-soname,{soname}", "-Wl,-z,defs", "-o", str(output / soname),
               "-I", str(include)]
    if folder == "turbojpeg":
        command.extend(("-DSIZEOF_SIZE_T=8", "-I", str(include / "x64")))
    subprocess.run([*command, *(str(include / name) for name in names), "-lm"], check=True)
