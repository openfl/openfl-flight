#!/bin/sh
set -eu

if [ "$#" -eq 0 ]; then
  printf '%s\n' 'Supply the native application auto-exit probe command and its arguments.' >&2
  exit 2
fi

work=$(mktemp -d)
trap 'rm -r "$work"' EXIT
for mode in automatic veto disabled replacement; do
  status=0
  SDL_VIDEO_DRIVER=x11 "$@" "$mode" "$work" || status=$?
  case "$mode:$status" in
    automatic:0|veto:31|disabled:32|replacement:33) printf 'PASS %s exit status %s\n' "$mode" "$status" ;;
    *) printf 'Unexpected %s exit status %s\n' "$mode" "$status" >&2; exit 1 ;;
  esac
done
