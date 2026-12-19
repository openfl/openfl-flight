#!/usr/bin/env bash
set -eu
p=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$p/../.." && pwd)
cd "$root"
. build/quimby-flight-08/gate-env.sh
binding="$p/gate-final-out/url-loader-native/hl/openfl_stage3d.hdll"
executable="$p/gate-final-out/url-loader-native/cpp/NativeURLLoaderLoopback"
for lane in hl cpp; do
  case "$lane" in hl) binary="$binding";; cpp) binary="$executable";; esac
  test -f "$binary"
  env LD_LIBRARY_PATH="$(dirname "$binary")${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" ldd "$binary" > "$p/logs/ldd-$lane.log"
  readelf -d "$binary" > "$p/logs/dynamic-$lane.log"
  if grep -Eq 'libcurl\.so|not found' "$p/logs/ldd-$lane.log"; then exit 1; fi
done
