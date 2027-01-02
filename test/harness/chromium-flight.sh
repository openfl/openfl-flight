#!/usr/bin/env bash
# Chromium for Flight web routes in containers where SwiftShader's Vulkan backend cannot start, so
# WebGL2 is unavailable. Pass this script wherever a runner takes a Chromium executable
# (--chromium for test/harness/openfl-suite/run.py, CHROMIUM for the other checks).
#
# It drops the callers' SwiftShader and GL selection flags and runs ANGLE over the system GL (Mesa
# under Xvfb). The real browser comes from CHROMIUM_BINARY, else CHROMIUM when that is not this
# script, else `chromium` on PATH.
set -euo pipefail
self=$(readlink -f "${BASH_SOURCE[0]}")
browser=${CHROMIUM_BINARY:-}
if [ -z "$browser" ] && [ -n "${CHROMIUM:-}" ] && [ "$(readlink -f "$(command -v "$CHROMIUM" || echo "$CHROMIUM")")" != "$self" ]; then
	browser=$CHROMIUM
fi
browser=${browser:-chromium}
if [ "$(readlink -f "$(command -v "$browser" || echo "$browser")")" = "$self" ]; then
	echo "chromium-flight.sh: set CHROMIUM_BINARY to the real Chromium executable" >&2
	exit 2
fi
args=()
for argument in "$@"; do
	case $argument in
		--use-gl=*|--use-angle=*|--enable-unsafe-swiftshader) ;;
		*) args+=("$argument") ;;
	esac
done
# Chromium's singleton socket lives under TMPDIR and is limited to a 108-byte Unix socket path.
tmpdir=${TMPDIR:-}
if [ -z "$tmpdir" ] || [ "${#tmpdir}" -gt 60 ]; then
	export TMPDIR=/tmp/chromium-flight-$(id -u)
	mkdir -p "$TMPDIR"
fi
# The backend browser-gl.mjs gives the Node launchers (OPENFL_BROWSER_ANGLE, else ANGLE over Mesa GL through EGL)
exec "$browser" --use-gl=angle --use-angle="${OPENFL_BROWSER_ANGLE:-gl-egl}" --ignore-gpu-blocklist "${args[@]}"
