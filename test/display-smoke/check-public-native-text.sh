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

mkdir "$work/storage" "$work/bin" "$work/xdg"
# lime opens links through /usr/bin/xdg-open, as stock Lime 8.4.0 does. With no desktop and no scheme handler in
# the empty XDG folders, xdg-open hands the URL to $BROWSER, this stub.
cat > "$work/bin/xdg-open" <<'EOF'
#!/bin/sh
printf '%s\n' "$#" "$@" > "$OPENFL_TEXT_LINK_RESULT.tmp"
mv "$OPENFL_TEXT_LINK_RESULT.tmp" "$OPENFL_TEXT_LINK_RESULT"
EOF
chmod +x "$work/bin/xdg-open"
printf '%s\n' 1 'https://example.invalid/open?note=%E2%98%83&next=2' > "$work/expected-url"
: > "$work/probe.log"
env -u XDG_CURRENT_DESKTOP -u DESKTOP_SESSION -u KDE_FULL_SESSION -u GNOME_DESKTOP_SESSION_ID \
  BROWSER="$work/bin/xdg-open" XDG_DATA_HOME="$work/xdg" XDG_DATA_DIRS="$work/xdg" XDG_CONFIG_HOME="$work/xdg" XDG_CONFIG_DIRS="$work/xdg" \
  SDL_VIDEO_DRIVER=x11 PATH="$work/bin:$PATH" DBUS_SESSION_BUS_ADDRESS="unix:path=$work/no-dbus" \
  OPENFL_TEXT_LINK_RESULT="$work/opened-url" "$@" "$font" "$work/storage" > "$work/probe.log" 2>&1 &
probe=$!
window=
ready=
for _ in $(seq 1 120); do
  ready=$(awk '/^OPENFL_PUBLIC_TEXT_READY / { print $2, $3, $4, $5, $6, $7; exit }' "$work/probe.log")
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
read -r external_x event_x link_y drag_start drag_end drag_y <<EOF
$ready
EOF
if ! xdotool windowfocus --sync "$window" \
  || ! xdotool mousemove --window "$window" 26 30 click --repeat 3 --delay 80 1 \
  || ! xdotool key --delay 80 ctrl+a b x ctrl+a ctrl+c End ctrl+v; then
  cat "$work/probe.log" >&2
  exit 1
fi
wait_for_probe() {
  marker=$1
  for _ in $(seq 1 90); do
    if awk -v marker="$marker" '$0 == marker { seen = 1 } END { exit !seen }' "$work/probe.log"; then return 0; fi
    if ! kill -0 "$probe" 2>/dev/null; then break; fi
    sleep 0.05
  done
  cat "$work/probe.log" >&2
  printf 'Did not see %s.\n' "$marker" >&2
  return 1
}
wait_for_probe OPENFL_PUBLIC_TEXT_BLINK
if ! xdotool mousemove --window "$window" "$drag_start" "$drag_y" mousedown 1 \
  || ! xdotool mousemove --window "$window" "$drag_end" "$drag_y" mouseup 1 \
  || ! xdotool click --repeat 2 --delay 120 5; then
  cat "$work/probe.log" >&2
  exit 1
fi
wait_for_probe OPENFL_PUBLIC_TEXT_INTERACTION
xdotool mousemove --window "$window" "$external_x" "$link_y" click 1

for _ in $(seq 1 40); do
  if [ -f "$work/opened-url" ] || ! kill -0 "$probe" 2>/dev/null; then break; fi
  sleep 0.05
done
if ! cmp -s "$work/expected-url" "$work/opened-url"; then
  cat "$work/probe.log" >&2
  if [ -f "$work/opened-url" ]; then cat "$work/opened-url" >&2; fi
  printf '%s\n' 'The system opener did not receive the expected TextField hyperlink.' >&2
  exit 1
fi
if ! xdotool mousemove --window "$window" "$event_x" "$link_y" click 1; then
  cat "$work/probe.log" >&2
  exit 1
fi
if ! wait "$probe"; then
  cat "$work/probe.log" >&2
  exit 1
fi
probe=
cat "$work/probe.log"
