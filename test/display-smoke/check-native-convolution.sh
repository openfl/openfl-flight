#!/bin/sh
# Presents ConvolutionFlashProbe --screen and compares the window with the probe's expected pixels.
# Usage: check-native-convolution.sh <probe command...>; the storage directory is appended.
set -eu
work=$(mktemp -d)
mkdir "$work/storage"
probe=
cleanup() {
  if [ -n "$probe" ]; then kill "$probe" 2>/dev/null || true; fi
  rm -rf "$work"
}
trap cleanup EXIT HUP INT TERM
"$@" --screen "$work/storage" > "$work/probe.log" 2>&1 &
probe=$!
for _ in $(seq 1 400); do
  if grep -q '^OPENFL_CONVOLUTION_READY$' "$work/probe.log"; then break; fi
  if ! kill -0 "$probe" 2>/dev/null; then cat "$work/probe.log" >&2; exit 1; fi
  sleep 0.05
done
grep -q '^OPENFL_CONVOLUTION_READY$' "$work/probe.log" || { cat "$work/probe.log" >&2; echo 'The convolution probe did not become ready.' >&2; exit 1; }
window=$(xdotool search --onlyvisible --pid "$probe" | head -n 1)
[ -n "$window" ] || window=$(xdotool search --onlyvisible --name '^OpenFL Flash convolution$' | head -n 1)
sleep 0.3
import -window "$window" "$work/frame.png"
failures=0
checked=0
while read -r marker name x y expected; do
  actual=$(convert "$work/frame.png" -format "%[hex:p{$x,$y}]" info: | cut -c1-6)
  checked=$((checked + 1))
  if [ "$actual" != "$expected" ]; then
    failures=$((failures + 1))
    [ "$failures" -le 5 ] && printf '%s at %s,%s: expected %s, got %s\n' "$name" "$x" "$y" "$expected" "$actual" >&2
  fi
done <<PIXELS
$(grep '^OPENFL_CONVOLUTION_EXPECT ' "$work/probe.log")
PIXELS
if [ "$failures" -ne 0 ]; then echo "FAIL $failures of $checked convolution pixels" >&2; exit 1; fi
echo "PASS Flash convolution on screen ($checked pixels, ${OPENFL_FLIGHT_TEST_BACKEND:-default})"
