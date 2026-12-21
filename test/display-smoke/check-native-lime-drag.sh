#!/bin/sh
set -eu

# Drives test/flight-app/LimeDragProbe under X11: text and files dragged onto its drop target by xdnd-send.py, as
# another application drags them, then text dragged out of its source window onto its target with xdotool's
# pointer, so the application is both the drag's source and its target.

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
    grep -qx 'READY Lime Drag Probe' "$log" && break
    sleep 0.05
done
grep -qx 'READY Lime Drag Probe' "$log"
grep -qx 'SUPPORTED true TARGET true' "$log"
sleep 0.3

# Dropped as a target takes it, in one piece
text='Dropped café 漢
on two lines'
python3 -I "$here/xdnd-send.py" "Lime Drag Probe" text "$text" | grep -qx 'finished accepted=1 action=XdndActionCopy'
python3 -I "$here/xdnd-send.py" "Lime Drag Probe" files "$dir/Dropped/one.txt" "$dir/Dropped/caf é.txt" | grep -qx 'finished accepted=1 action=XdndActionCopy'
for attempt in $(seq 1 200); do
    test "$(grep -c '^REAL end$' "$log")" = 2 && break
    sleep 0.05
done

# Pressed in the source window, the text is dragged across to the target and dropped
eval "$(xdotool search --name '^Lime Drag Probe Source$' getwindowgeometry --shell)"
xdotool mousemove $((X + 30)) $((Y + 30))
sleep 0.3
xdotool mousedown 1
sleep 0.3
for step in 1 2 3 4 5 6 7 8; do
    xdotool mousemove $((X + 30 - step * 45)) $((Y + 40))
    sleep 0.1
done
sleep 0.4
xdotool mouseup 1
for attempt in $(seq 1 200); do
    grep -q '^REAL out ' "$log" && break
    sleep 0.05
done

files="$dir/Dropped/one.txt,$dir/Dropped/caf é.txt"
expected="REAL enter allowed=1 text=$text files=null url=null has=1000
REAL drop action=1 text=$text files=null url=null has=1000
REAL start
REAL text $text
REAL end
REAL enter allowed=1 text=null files=$files url=null has=0001
REAL drop action=1 text=null files=$files url=null has=0001
REAL start
REAL file $dir/Dropped/one.txt
REAL file $dir/Dropped/caf é.txt
REAL end
REAL enter allowed=1 text=dragged out café files=null url=null has=1000
REAL over
REAL drop action=1 text=dragged out café files=null url=null has=1000
REAL start
REAL text dragged out café
REAL end
REAL out 1"

test "$(sed -n '/^REAL /,$p' "$log" | grep -v '^REAL over$' | sed '/^REAL enter allowed=1 text=dragged/a REAL over')" = "$expected"
echo "drag check passed"
