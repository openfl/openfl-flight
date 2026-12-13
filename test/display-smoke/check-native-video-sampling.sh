#!/bin/sh
set -eu

if [ "$#" -eq 0 ]; then
  printf '%s\n' 'Supply the native Video sampling probe command.' >&2
  exit 2
fi

work=$(mktemp -d)
probe=
cleanup() {
  if [ -n "$probe" ]; then kill "$probe" 2>/dev/null || true; fi
  rm -rf "$work"
}
trap cleanup EXIT HUP INT TERM

SDL_VIDEO_DRIVER=x11 "$@" "$work" > "$work/probe.log" 2>&1 &
probe=$!

wait_for_marker() {
  for _ in $(seq 1 150); do
    if rg -Fxq "$1" "$work/probe.log"; then return; fi
    if ! kill -0 "$probe" 2>/dev/null; then break; fi
    sleep 0.04
  done
  cat "$work/probe.log" >&2
  printf 'Missing video sampling marker %s\n' "$1" >&2
  exit 1
}

wait_for_marker OPENFL_NATIVE_VIDEO_READY
window=$(xdotool search --onlyvisible --pid "$probe" | head -n 1)
test -n "$window"

check_pixels() {
  for _ in $(seq 1 100); do
    if timeout 3s import -window "$window" "$work/frame.png" 2>/dev/null; then
      colors=$(convert "$work/frame.png" -format "%[hex:p{$1,15}]:%[hex:p{$2,15}]:%[hex:p{48,15}]:%[hex:p{70,15}]" info:)
      if python3 - "$colors" <<'PY'
import sys

try:
    nearest, linear, white, background = [
        tuple(bytes.fromhex(color[:6])) for color in sys.argv[1].split(":")
    ]
except ValueError:
    raise SystemExit(1)
if not (max(nearest) < 32 and min(linear) > 64 and max(linear) < 192
        and min(white) > 208 and background == (48, 32, 64)):
    raise SystemExit(1)
PY
      then
        printf 'PASS nearest, linear, bright and background pixels %s\n' "$colors"
        return
      fi
    fi
    sleep 0.04
  done
  cat "$work/probe.log" >&2
  printf 'Unexpected video sampler pixels %s\n' "${colors:-unavailable}" >&2
  exit 1
}

check_closed_pixels() {
  for _ in $(seq 1 100); do
    if timeout 3s import -window "$window" "$work/frame.png" 2>/dev/null; then
      colors=$(convert "$work/frame.png" -format '%[hex:p{31,15}]:%[hex:p{103,15}]:%[hex:p{120,15}]' info:)
      if [ "$(printf '%s' "$colors" | tr '[:lower:]' '[:upper:]')" = "$1" ]; then
        return
      fi
    fi
    sleep 0.04
  done
  cat "$work/probe.log" >&2
  printf 'Expected video lifecycle pixels %s, saw %s\n' "$1" "${colors:-unavailable}" >&2
  exit 1
}

check_pixels 31 103
touch "$work/swap"
wait_for_marker OPENFL_NATIVE_VIDEO_SWAPPED
check_pixels 103 31
touch "$work/close"
wait_for_marker OPENFL_NATIVE_VIDEO_CLOSED
check_closed_pixels 302040:000000:FFFFFF
touch "$work/dispose"
wait_for_marker OPENFL_NATIVE_VIDEO_DISPOSED
check_closed_pixels 302040:302040:302040
touch "$work/finish"
if ! wait "$probe"; then
  cat "$work/probe.log" >&2
  exit 1
fi
probe=
cat "$work/probe.log"
