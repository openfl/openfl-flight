#!/bin/sh
set -eu

if [ "$#" -lt 2 ]; then
  printf '%s\n' 'Supply the absolute fixture font path and the public desktop text probe command.' >&2
  exit 2
fi
font=$1
shift
work=$(mktemp -d)
probe=
cleanup() {
  if [ -n "$probe" ]; then kill "$probe" 2>/dev/null || true; fi
  rm -r "$work"
}
trap cleanup EXIT HUP INT TERM

mkdir "$work/storage"
: > "$work/probe.log"
SDL_VIDEO_DRIVER=x11 "$@" "$font" "$work/storage" > "$work/probe.log" 2>&1 &
probe=$!
window=
ready=
for _ in $(seq 1 120); do
  ready=$(awk '/^OPENFL_PUBLIC_TEXT_READY / { print $2, $3; exit }' "$work/probe.log")
  if [ -n "$ready" ]; then
    window=$(xdotool search --onlyvisible --pid "$probe" | head -n 1)
    if [ -n "$window" ]; then break; fi
  fi
  if ! kill -0 "$probe" 2>/dev/null; then break; fi
  sleep 0.05
done
if [ -z "$window" ]; then
  cat "$work/probe.log" >&2
  printf '%s\n' 'The public desktop TextField probe did not map a visible window.' >&2
  exit 1
fi
read -r link_x link_y <<EOF
$ready
EOF
if ! xdotool windowfocus --sync "$window" \
  || ! xdotool mousemove --window "$window" 26 30 click --repeat 3 --delay 80 1 \
  || ! xdotool key --delay 80 ctrl+a b x ctrl+a ctrl+c End ctrl+v \
  || ! xdotool mousemove --window "$window" "$link_x" "$link_y" click 1; then
  cat "$work/probe.log" >&2
  exit 1
fi
if ! wait "$probe"; then
  cat "$work/probe.log" >&2
  exit 1
fi
probe=
cat "$work/probe.log"
