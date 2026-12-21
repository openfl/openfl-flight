#!/bin/sh
set -eu

# Drives test/flight-app/LimeDropProbe with real XDND drops from xdnd-send.py, under X11.
# --files-only is for a Winit build, which takes only files and refuses text.
files_only=false
if test "${1:-}" = --files-only; then
    files_only=true
    shift
fi

here=$(cd "$(dirname "$0")" && pwd)
dir=$(mktemp -d)
log="$dir/log"
mkdir "$dir/Dropped"
: > "$dir/Dropped/one.txt"
: > "$dir/Dropped/caf é.txt"

"$@" > "$log" 2>&1 &
app=$!
trap 'kill "$app" 2>/dev/null || true; cat "$log"; rm -rf "$dir"' EXIT
trap 'exit 1' INT TERM

for attempt in $(seq 1 200); do
    grep -qx 'READY Lime Drop Probe' "$log" && break
    sleep 0.05
done
grep -qx 'READY Lime Drop Probe' "$log"
sleep 0.3

text='Dropped café 漢
on two lines'
python3 -I "$here/xdnd-send.py" "Lime Drop Probe" text "$text"
python3 -I "$here/xdnd-send.py" "Lime Drop Probe" files "$dir/Dropped/one.txt" "$dir/Dropped/caf é.txt"
python3 -I "$here/xdnd-send.py" "Lime Drop Probe Other" text "other"
sleep 0.5

if $files_only; then
    expected="REAL window start
REAL window file $dir/Dropped/one.txt
REAL window file $dir/Dropped/caf é.txt
REAL window end"
else
    # SDL on X11 gives each line of dropped text as its own text drop
    expected="REAL window start
REAL window text Dropped café 漢
REAL window text on two lines
REAL window end
REAL window start
REAL window file $dir/Dropped/one.txt
REAL window file $dir/Dropped/caf é.txt
REAL window end
REAL other start
REAL other text other
REAL other end"
fi

test "$(grep -c '^PASS ' "$log")" = 4
! grep -q '^FAIL' "$log"
test "$(grep '^REAL ' "$log")" = "$expected"
echo "drop check passed"
