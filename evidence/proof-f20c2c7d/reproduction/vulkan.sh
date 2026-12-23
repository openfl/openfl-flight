#!/usr/bin/env bash
set -eo pipefail
. "$(dirname "$0")/env.sh"
export VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json
export LP_NUM_THREADS=2
source="$p/product/test/harness/lime/vendor/lime-8.4.0-rc.1/tests/vulkan-smoke"
project="$p/vulkan-smoke"
mkdir -p "$project" "$p/vulkan-registry"
cp -a "$source/." "$project/"
sed -i '/<source path="Source"/i\	<haxedef name="lime" value="8.4.0-rc.1" />' "$project/project.xml"
export HAXELIB_PATH="$p/vulkan-registry"
for lib in "hxcpp:$HXCPP_HAXELIB" "flight:$FLIGHT_DESKTOP_PACKAGE" "lime:$p/product/lime" "openfl:$p/product/openfl" "flighthost:$p/product/host"; do
  mkdir -p "$HAXELIB_PATH/${lib%%:*}"
  printf '%s\n' "${lib#*:}" > "$HAXELIB_PATH/${lib%%:*}/.dev"
done
for lib in hxp format; do
  dir="$p/vulkan-deps/$lib"
  mkdir -p "$dir" "$HAXELIB_PATH/$lib"
  unzip -oq "$agent/flight-08-wrap-evidence/pins/$lib.zip" -d "$dir"
  manifest=$(find "$dir" -name haxelib.json -print -quit)
  test -f "$manifest"
  dirname "$manifest" > "$HAXELIB_PATH/$lib/.dev"
done
cd "$project"
record() {
  local label=$1 code=0
  shift
  "$@" > "$p/logs/$label.log" 2>&1 || code=$?
  printf '%s\n' "$code" > "$p/logs/$label.exit"
  return "$code"
}
record vulkan-info vulkaninfo --summary || :
for lane in hl cpp; do
  flags=()
  target=linux
  if [[ "$lane" == hl ]]; then flags=(-hl); target=hl; fi
  for backend in sdl winit; do
    define=()
    if [[ "$backend" == winit ]]; then define=(-Dopenfl_flight_winit); fi
    label="vulkan-$lane-$backend"
    record "$label-build" timeout 3600 haxelib run lime build linux "${flags[@]}" "${define[@]}" -release || continue
    binary="$project/Export/$target/bin/LimeVulkanSmoke"
    (cd "$(dirname "$binary")" && record "$label-run" env OPENFL_FLIGHT_TEST_BACKEND="$backend" timeout 240 xvfb-run -a "$binary") || :
  done
done
