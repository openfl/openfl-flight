#!/bin/sh
set -eu

ready=OPENFL_CAIRO_STAGE_READY
case "${1:-}" in
  --cache) ready=OPENFL_CAIRO_CACHE_READY; shift ;;
  --bitmap-cache) ready=OPENFL_CAIRO_BITMAP_CACHE_READY; shift ;;
  --redraw) ready=OPENFL_CAIRO_REDRAW_READY; shift ;;
  --filters) ready=OPENFL_CAIRO_FILTER_READY; shift ;;
  --button) ready=OPENFL_CAIRO_BUTTON_READY; shift ;;
  --tilemap) ready=OPENFL_CAIRO_TILEMAP_READY; shift ;;
esac

work=$(mktemp -d)
probe=
cleanup() {
  if [ -n "$probe" ]; then
    kill -KILL "$probe" 2>/dev/null || true
    wait "$probe" 2>/dev/null || true
  fi
  rm -rf "$work"
}
trap cleanup EXIT

SDL_VIDEO_DRIVER=x11 "$@" "$work" > "$work/probe.log" 2>&1 &
probe=$!

for _ in $(seq 1 150); do
  if rg -Fxq "$ready" "$work/probe.log"; then break; fi
  if ! kill -0 "$probe" 2>/dev/null; then break; fi
  sleep 0.04
done
if ! rg -Fxq "$ready" "$work/probe.log"; then
  cat "$work/probe.log" >&2
  exit 1
fi

find_window() {
  for id in $(xdotool search --onlyvisible --pid "$probe"); do
    if [ "$(xdotool getwindowname "$id")" = "OpenFL Cairo $1" ]; then
      printf '%s\n' "$id"
      return
    fi
  done
  printf 'Could not find the Cairo %s window.\n' "$1" >&2
  return 1
}

check_window() {
  window=$(find_window "$1")
  import -window "$window" "$work/frame.png"
  size=$(identify -format '%wx%h' "$work/frame.png")
  convert "$work/frame.png" -depth 8 RGB:"$work/frame.rgb"
  actual=$(sha256sum "$work/frame.rgb" | cut -d ' ' -f 1)
  if [ "$size" != "$2" ] || [ "$actual" != "$3" ]; then
    printf 'Cairo %s frame differs from OpenFL 9.5.2. Size %s, SHA-256 %s.\n' "$1" "$size" "$actual" >&2
    exit 1
  fi
}

# The marker can arrive before the current frame is presented.
sleep 0.15
case "$ready" in
  OPENFL_CAIRO_CACHE_READY)
    check_window 'cached render event' 128x64 1d9c350ac5e6f4db61ba9552e0854593d418f3f8c789f333c3665cb8d3cfe5ba
    printf 'PASS Cairo cached Stage callbacks and pixels\n'
    ;;
  OPENFL_CAIRO_BITMAP_CACHE_READY)
    check_window 'bitmap cache' 64x48 5ccd9ce2d9944ea28729b668f53a02da21d46bd3887e283b504003290a9e7686
    printf 'PASS nested Cairo Bitmap cache callbacks and pixels\n'
    ;;
  OPENFL_CAIRO_REDRAW_READY)
    check_window 'redraw' 72x56 62c42e7c20cfc1b2b9e3db69d6412857c726785865615eb51b9968c6282a9857
    printf 'PASS Cairo redraw scheduling and pixels\n'
    ;;
  OPENFL_CAIRO_FILTER_READY)
    check_window 'filters' 190x68 8533bcf541839922e08f120e261e00face3100213322eb353f531706c6e126b7
    printf 'PASS Cairo blur, glow, and drop-shadow pixels\n'
    ;;
  OPENFL_CAIRO_BUTTON_READY)
    check_window 'button' 64x48 86b98faf46c6a24ef00886792becaf6078ff00a3c60631109a16892177a5f742
    printf 'PASS Cairo SimpleButton Stage callbacks and pixels\n'
    ;;
  OPENFL_CAIRO_TILEMAP_READY)
    check_window 'tilemap' 72x54 bd5e4609bd3f359b2f2b4a184c4881d2f075937f2ca1b3a83025c5b834918994
    printf 'PASS Cairo Tilemap Stage callbacks and pixels\n'
    ;;
  *)
    check_window primary 100x72 f0193960c80db95f10f735500c442305286332f92303a8cc6bd80d1898251670
    check_window secondary 108x76 12771802a34eee3fd01b40bc7521b33ce28e6beff679420e61830acdf77fc446
    printf 'PASS primary and secondary Cairo Stage pixels\n'
    ;;
esac
