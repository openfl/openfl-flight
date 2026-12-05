#!/bin/sh
set -eu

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
  if rg -q '^OPENFL_CAIRO_STAGE_READY$' "$work/probe.log"; then break; fi
  if ! kill -0 "$probe" 2>/dev/null; then break; fi
  sleep 0.04
done
if ! rg -q '^OPENFL_CAIRO_STAGE_READY$' "$work/probe.log"; then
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

# Let the render pass present after the second window signals from its listener.
sleep 0.15
check_window primary 100x72 f0193960c80db95f10f735500c442305286332f92303a8cc6bd80d1898251670
check_window secondary 108x76 12771802a34eee3fd01b40bc7521b33ce28e6beff679420e61830acdf77fc446
printf 'PASS primary and secondary Cairo Stage pixels\n'
