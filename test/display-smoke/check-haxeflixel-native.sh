#!/bin/sh
set -eu

work=$(mktemp -d)
probe=
cleanup() {
  if [ -n "$probe" ]; then kill "$probe" 2>/dev/null || true; fi
  rm -rf "$work"
}
trap cleanup EXIT HUP INT TERM

SDL_VIDEODRIVER=x11 "$1" >"$work/probe.log" 2>&1 &
probe=$!
for attempt in $(seq 1 100); do
  if ! kill -0 "$probe" 2>/dev/null; then break; fi
  window=$(xdotool search --all --onlyvisible --pid "$probe" --name "^$2$" 2>/dev/null | head -n 1)
  if [ -n "$window" ] && import -window "$window" "$work/frame.png" >/dev/null 2>&1; then
    colors=$(convert "$work/frame.png" -format '%k' info:)
    if [ "$colors" -gt 2 ]; then
      printf '%s\n' 'PASS HaxeFlixel Linux startup and artwork'
      exit 0
    fi
  fi
  sleep 0.1
done
cat "$work/probe.log" >&2
printf '%s\n' 'The HaxeFlixel window did not render artwork.' >&2
exit 1
