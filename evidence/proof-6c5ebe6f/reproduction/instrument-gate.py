from pathlib import Path
import re
import shlex
import sys

source, destination = (Path(a) for a in sys.argv[1:])
lines = source.read_text().splitlines(True)
header = '''#!/usr/bin/env bash
set -u
quimby_step_number=0
quimby_step() {
    local quimby_line=$1 quimby_command=$2 quimby_status=0 quimby_log
    ((quimby_step_number+=1))
    printf -v quimby_log '%s/%03d-L%03d.log' "$GATE_STEP_LOGS" "$quimby_step_number" "$quimby_line"
    printf 'RUN %03d L%03d %s\\n' "$quimby_step_number" "$quimby_line" "${quimby_command%%$'\\n'*}"
    eval "$quimby_command" > "$quimby_log" 2>&1 || quimby_status=$?
    printf '%s\\t%s\\t%s\\t%s\\t%s\\n' "$quimby_step_number" "$quimby_line" "$quimby_status" "${quimby_log##*/}" "${quimby_command//$'\\n'/ }" >> "$GATE_STEP_TABLE"
    return "$quimby_status"
}
'''
output = [header]
i = 2
while i < len(lines):
    line_number = i + 1
    line = lines[i]
    i += 1
    while line.rstrip().endswith("\\") and i < len(lines):
        line += lines[i]
        i += 1
    text = line.strip()
    if text.startswith('cd "$(dirname'):
        output.append('cd "$GATE_PRODUCT" || exit $?\n')
        continue
    plain = re.sub(r"\\\n\s*", " ", text)
    is_command = re.match(r'^(?:node |sh |xvfb-run |\(|"\$|\$\{CC|(?:[A-Z_]+=(?:"[^"]*"|[^ ]+) )+)', plain)
    if not is_command:
        output.append(line)
        continue
    command, sep, tail = plain.partition(" || ")
    remainder = (sep + tail) if sep else ""
    output.append(f"quimby_step {line_number} {shlex.quote(command)}{remainder}\n")
destination.write_text("".join(output))
