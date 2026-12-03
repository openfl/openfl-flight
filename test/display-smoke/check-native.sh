#!/bin/sh
set -eu

if [ "$#" -eq 0 ]; then
  printf '%s\n' 'Supply the native probe command and its arguments.' >&2
  exit 2
fi

work=$(mktemp -d)
mkdir "$work/storage"
probe=
cleanup() {
  if [ -n "$probe" ]; then kill "$probe" 2>/dev/null || true; fi
  rm -rf "$work"
}
trap cleanup EXIT HUP INT TERM

"$@" "$work/storage" > "$work/probe.log" 2>&1 &
probe=$!
for _ in $(seq 1 100); do
  if grep -q '^OPENFL_FLIGHT_NATIVE_FRAME_READY$' "$work/probe.log"; then break; fi
  if ! kill -0 "$probe" 2>/dev/null; then
    cat "$work/probe.log" >&2
    exit 1
  fi
  sleep 0.05
done
if ! grep -q '^OPENFL_FLIGHT_NATIVE_FRAME_READY$' "$work/probe.log"; then
  cat "$work/probe.log" >&2
  printf '%s\n' 'The frame probe did not become ready.' >&2
  exit 1
fi

window=$(xdotool search --name '^OpenFL Flight frame smoke$' | head -n 1)
[ -n "$window" ]
# Sample the displayed window after the GPU completes a submitted frame.
pixels_ready=false
for _ in $(seq 1 30); do
  import -window "$window" "$work/frame.png"
  background=$(convert "$work/frame.png" -format '%[hex:p{20,22}]' info:)
  bitmap=$(convert "$work/frame.png" -format '%[hex:p{85,28}]' info:)
  case "$background:$bitmap" in
    111111*:29A86F*) pixels_ready=true; break ;;
  esac
  sleep 0.05
done
if [ "$pixels_ready" = false ]; then
  cat "$work/probe.log" >&2
  printf 'Unexpected presented pixels: background=%s bitmap=%s\n' "$background" "$bitmap" >&2
  exit 1
fi

if [ -n "${OPENFL_FLIGHT_TEST_BACKEND:-}" ]; then
  xdotool mousemove --window "$window" 85 28 click 1 click 4
else
  xdotool mousemove --window "$window" 85 28 mousedown 1
fi
if ! wait "$probe"; then
  cat "$work/probe.log" >&2
  exit 1
fi
probe=
cat "$work/probe.log"
