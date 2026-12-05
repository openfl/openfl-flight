#!/bin/sh
set -eu

mode=order
case "${1:-}" in
  --shader) mode=shader; shift ;;
  --cached) mode=cached; shift ;;
esac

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
case "$mode" in
  shader)
    sample=$(convert "$capture/frame.png" -format '%wx%h %[pixel:p{2,2}] %[pixel:p{19,20}] %[pixel:p{23,20}] %[pixel:p{27,20}] %[pixel:p{31,20}] %[pixel:p{34,28}]' info:)
    expected='96x64 srgb(20,40,60) srgb(32,44,54) srgb(80,60,36) srgb(32,44,54) srgb(80,60,36) srgb(20,40,60)'
    label='shader pixels'
    ;;
  cached)
    sample=$(convert "$capture/frame.png" -format '%wx%h %[pixel:p{3,3}] %[pixel:p{16,16}] %[pixel:p{51,14}] %[pixel:p{55,14}] %[pixel:p{58,17}] %[pixel:p{95,16}]' info:)
    expected='128x64 srgb(20,40,64) srgb(33,95,160) srgb(20,40,64) srgb(17,119,85) srgb(204,51,102) srgb(102,51,204)'
    label='cache and filter pixels'
    ;;
  order)
    sample=$(convert "$capture/frame.png" -format '%wx%h %[pixel:p{2,2}] %[pixel:p{29,25}] %[pixel:p{37,18}] %[pixel:p{51,30}] %[pixel:p{74,42}]' info:)
    expected='96x64 srgb(20,40,60) srgb(192,32,96) srgb(29,192,64) srgb(224,176,32) srgb(224,176,32)'
    label='custom draw order'
    ;;
esac
if [ "$sample" != "$expected" ]; then
  printf 'Unexpected render event pixels\nExpected %s\nGot      %s\n' "$expected" "$sample"
  exit 1
fi
printf 'PASS native SDL RenderEvent %s\n' "$label"
