#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
hl=/tmp/integration-hashlink
runtime="$p/hashlink-fmt"
mkdir -p "$runtime"
mapfile -t sources < <(python3 - "$hl" <<'PY'
from pathlib import Path
import re, sys
hl=Path(sys.argv[1])
cmake=(hl/"libs/fmt/CMakeLists.txt").read_text().split("else()\n    find_package")[0]
for name in re.findall(r"^\s+\$\{INCLUDES_BASE_DIR\}/(\S+\.c)\s*$", cmake, re.MULTILINE):
    yield_name="turbojpeg/jsimd_none.c" if name=="turbojpeg/jsimd.c" else name
    print(hl/"include"/yield_name)
for file in ("fmt.c","sha1.c","dxt.c","mikkt.c"):
    print(hl/"libs/fmt"/file)
print(hl/"include/mikktspace/mikktspace.c")
PY
)
record() {
  local label=$1 code=0
  shift
  "$@" > "$p/logs/$label.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/$label.exit"
  return "$code"
}
record fmt-build cc -shared -fPIC -O2 -D_GNU_SOURCE -DLIBHL_EXPORTS -Wl,-z,defs \
  -I "$hl/src" -I "$hl/include/zlib" -I "$hl/include/png" -I "$hl/include/turbojpeg" \
  -I "$hl/include/vorbis" -I "$hl/include/minimp3" -I "$hl/include/mikktspace" \
  -o "$runtime/fmt.hdll" "${sources[@]}" -L "$hl" -lhl -lm
export LIBGL_ALWAYS_SOFTWARE=1 OPENFL_FLIGHT_TEST_BACKEND=sdl SDL_VIDEODRIVER=x11 SDL_VIDEO_DRIVER=x11
export LD_LIBRARY_PATH="$runtime:/tmp/integration-flight-hx/.haxelib/lime/8,3,2/templates/bin/hl/Linux64:$LD_LIBRARY_PATH"
unset WAYLAND_DISPLAY WAYLAND_SOCKET
cd "$p/lime-text-hl"
record lime-text-hl-retry timeout 900 xvfb-run -a "$p/lime-text-hl/bin/hl/bin/TestMain"
