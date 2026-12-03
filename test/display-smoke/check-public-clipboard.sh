#!/bin/sh
set -eu

work=$(mktemp -d)
mkdir "$work/peer" "$work/adapter"
peer=
cleanup() {
  if [ -n "$peer" ]; then kill "$peer" 2>/dev/null || true; fi
  rm -rf "$work"
}
trap cleanup EXIT HUP INT TERM

export SDL_VIDEO_DRIVER=x11
"$@" peer "$work/peer" > "$work/peer.log" 2>&1 &
peer=$!
for _ in $(seq 1 100); do
  if grep -qx OPENFL_CLIPBOARD_READY "$work/peer.log"; then break; fi
  if ! kill -0 "$peer" 2>/dev/null; then break; fi
  sleep 0.05
done
if ! grep -qx OPENFL_CLIPBOARD_READY "$work/peer.log" || ! "$@" adapter "$work/adapter"; then
  cat "$work/peer.log" >&2
  exit 1
fi
if ! wait "$peer"; then
  cat "$work/peer.log" >&2
  exit 1
fi
peer=
cat "$work/peer.log"
