#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SAMPLES_DIR="$REPO_ROOT/test/openfl-samples"
TARGETS="${1:-neko cpp html5}"

PASS=0
FAIL=0
XFAIL=0
SKIP=0
RESULTS=()

# Known failures external to openfl-flight (not regressions)
KNOWN_FAILURES=(
  "demos/NyanCat"                    # needs swf haxelib
  "features/display/CustomRendering" # accesses OpenFL internal __textureID
  "features/ui/JoystickInput"        # lime.ui.Joystick.onTrackballMove missing in lime 8.3.2
)

is_known_failure() {
  local name=$1
  for kf in "${KNOWN_FAILURES[@]}"; do
    if [ "$name" = "$kf" ]; then return 0; fi
  done
  return 1
}

report() {
  local label=$1 status=$2
  if [ "$status" = "pass" ]; then
    PASS=$((PASS + 1))
    RESULTS+=("PASS  $label")
  elif [ "$status" = "skip" ]; then
    SKIP=$((SKIP + 1))
    RESULTS+=("SKIP  $label")
  elif [ "$status" = "xfail" ]; then
    XFAIL=$((XFAIL + 1))
    RESULTS+=("XFAIL $label")
  else
    FAIL=$((FAIL + 1))
    RESULTS+=("FAIL  $label")
  fi
}

if [ ! -d "$SAMPLES_DIR" ]; then
  echo "Error: missing sample checkout at $SAMPLES_DIR; provision openfl-samples before running conformance." >&2
  exit 1
fi

if ! command -v haxelib >/dev/null 2>&1; then
  echo "Error: haxelib is not on PATH; conformance requires Haxe, Lime, and the target toolchain." >&2
  exit 1
fi

if [ -z "${TARGETS//[[:space:]]/}" ]; then
  echo "Error: specify at least one conformance target." >&2
  exit 1
fi

# Collect sample directories (skip libraries/ which need extra haxelibs)
SAMPLE_DIRS=()
while IFS= read -r project; do
  dir=$(dirname "$project")
  case "$dir" in
    */libraries/*) continue ;;
  esac
  SAMPLE_DIRS+=("$dir")
done < <(find "$SAMPLES_DIR" -name "project.xml" -not -path "*/Export/*" | sort)

if [ ${#SAMPLE_DIRS[@]} -eq 0 ]; then
  echo "Error: no sample project.xml files found under $SAMPLES_DIR." >&2
  exit 1
fi

echo "openfl-flight conformance suite"
echo "================================"
echo "samples: ${#SAMPLE_DIRS[@]}"
echo "targets: $TARGETS"
echo ""

for target in $TARGETS; do
  echo ""
  echo "======== target: $target ========"

  for dir in "${SAMPLE_DIRS[@]}"; do
    name="${dir#$SAMPLES_DIR/}"
    label="[$target] $name"

    # Check for extra haxelib deps we might not have
    if grep -q 'haxelib name="actuate"' "$dir/project.xml" 2>/dev/null ||
       grep -q 'haxelib name="box2d"' "$dir/project.xml" 2>/dev/null ||
       grep -q 'haxelib name="layout"' "$dir/project.xml" 2>/dev/null; then
      report "$label" "skip"
      continue
    fi

    printf "  %-50s " "$name"

    target_flags=()
    if [ "$target" = html5 ] && [ -n "${FLIGHT_HX_ROOT:-}" ]; then
      target_flags+=(-Dopenfl_flight_esm)
    fi
    if output=$(cd "$dir" && haxelib run lime build "$target" \
      --haxelib-openfl="$REPO_ROOT" "${target_flags[@]}" 2>&1); then
      exit_code=0
    else
      exit_code=$?
    fi

    # A failed build can report linker/toolchain errors without Haxe diagnostics.
    if [ "$exit_code" -ne 0 ] ||
       grep -qE '^Error:|^[^ ]+\.hx:[0-9]+: characters [0-9]' <<< "$output"; then
      if is_known_failure "$name"; then
        report "$label" "xfail"
        echo "XFAIL (known)"
      else
        report "$label" "fail"
        echo "FAIL (exit $exit_code)"
        printf '%s\n' "$output" | sed -n '1,20s/^/    /p'
      fi
    else
      report "$label" "pass"
      echo "PASS"
    fi
  done
done

echo ""
echo "================================"
echo "CONFORMANCE SUMMARY"
echo "================================"
for r in "${RESULTS[@]}"; do
  echo "  $r"
done
echo ""
echo "  pass: $PASS  fail: $FAIL  xfail: $XFAIL  skip: $SKIP"
echo ""

if [ $FAIL -gt 0 ]; then
  exit 1
fi
