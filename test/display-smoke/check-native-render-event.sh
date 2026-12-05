#!/bin/sh
set -eu

capture=$(mktemp -d)
probe=
cleanup() {
  if [ -n "$probe" ]; then
    kill "$probe" 2>/dev/null || true
    wait "$probe" 2>/dev/null || true
  fi
  rm -rf "$capture"
}
trap cleanup EXIT

SDL_VIDEO_DRIVER=x11 "$@" > "$capture/probe.log" 2>&1 &
probe=$!
for attempt in $(seq 1 125); do
  if rg -q '^OPENFL_RENDER_EVENT_READY$' "$capture/probe.log"; then break; fi
  if ! kill -0 "$probe" 2>/dev/null; then break; fi
  sleep 0.06
done
if ! rg -q '^OPENFL_RENDER_EVENT_READY$' "$capture/probe.log"; then
  cat "$capture/probe.log"
  exit 1
fi

window=$(xdotool search --onlyvisible --pid "$probe" | head -n 1)
sleep 0.25
import -window "$window" "$capture/frame.png"
sample=$(convert "$capture/frame.png" -format '%wx%h %[pixel:p{2,2}] %[pixel:p{29,25}] %[pixel:p{37,18}] %[pixel:p{51,30}] %[pixel:p{74,42}]' info:)
expected='96x64 srgb(20,40,60) srgb(192,32,96) srgb(29,192,64) srgb(224,176,32) srgb(224,176,32)'
if [ "$sample" != "$expected" ]; then
  printf 'Unexpected render event pixels\nExpected %s\nGot      %s\n' "$expected" "$sample"
  exit 1
fi
printf 'PASS native SDL RenderEvent and custom draw order\n'
