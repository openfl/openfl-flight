#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.."; pwd)
cd "$root"
. build/quimby-flight-08/gate-env.sh
hl="$p/unit-cairo-hl/bin/hl/bin/openfl_cairo.hdll"
cpp="$p/unit-cairo-cpp/bin/linux/bin/TestMain.bin"
dependencies='lib(cairo|freetype|harfbuzz|pixman)([-.][^[:space:]]*)?\.so'
symbols='cairo_image_surface_create|FT_Init_FreeType|hb_buffer_create|pixman_image_create_bits'
code=0
for lane in hl cpp; do
  case "$lane" in
    hl) artifact="$hl" ;;
    cpp) artifact="$cpp" ;;
  esac
  if [[ ! -f "$artifact" ]]; then
    printf 'Missing artifact %s\n' "$artifact" > "$p/logs/link-$lane-error.log"
    code=1
    continue
  fi
  export LD_LIBRARY_PATH="$(dirname "$artifact"):$LD_LIBRARY_PATH"
  ldd "$artifact" > "$p/logs/link-$lane-ldd.log"
  readelf -d "$artifact" > "$p/logs/link-$lane-dynamic.log"
  nm --defined-only "$artifact" | grep -E " ($symbols)\$" > "$p/logs/link-$lane-nm-defined.log" || code=1
  nm -u "$artifact" > "$p/logs/link-$lane-nm-undefined.log"
  if grep -Eq "$dependencies|not found" "$p/logs/link-$lane-ldd.log"; then code=1; fi
  if grep -Eq " ($symbols)\$" "$p/logs/link-$lane-nm-undefined.log"; then code=1; fi
  for symbol in cairo_image_surface_create FT_Init_FreeType hb_buffer_create pixman_image_create_bits; do
    grep -q " $symbol\$" "$p/logs/link-$lane-nm-defined.log" || code=1
  done
done
exit "$code"
