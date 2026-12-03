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

# The probe sends input through X11 even when an SDL Wayland compositor is available.
SDL_VIDEO_DRIVER=x11 "$@" "$work/storage" > "$work/probe.log" 2>&1 &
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

window=$(xdotool search --onlyvisible --any --name --class \
  '^(OpenFL Flight frame smoke|Native(DesktopPointer|DisplayFrame)Smoke)$' | head -n 1)
if [ -z "$window" ]; then
  cat "$work/probe.log" >&2
  printf '%s\n' 'The native smoke window was not visible to X11.' >&2
  exit 1
fi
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
  dimensions=$(identify -format '%wx%h' "$work/frame.png")
  grown_area=$(convert "$work/frame.png" -format '%[hex:p{181,105}]' info:)
  case "$dimensions:$grown_area" in
    200x120:111111*) ;;
    *)
      cat "$work/probe.log" >&2
      printf 'Unexpected resized frame: dimensions=%s new pixel=%s\n' "$dimensions" "$grown_area" >&2
      exit 1
      ;;
  esac
  # X11 represents one detent as a scroll-button press. Winit treats both
  # edges of a synthetic scroll-button click as separate wheel events.
  xdotool mousemove --window "$window" 85 28 click 1 mousedown 4
else
  xdotool mousemove --window "$window" 85 28 mousedown 1
fi
if ! wait "$probe"; then
  cat "$work/probe.log" >&2
  exit 1
fi
probe=
if [ -n "${OPENFL_FLIGHT_TEST_BACKEND:-}" ]; then
  xdotool mouseup 4
fi
cat "$work/probe.log"
