#!/bin/sh
set -eu

test "$#" -eq 2 || { printf '%s\n' 'Usage: check-native-starling-stage3d.sh <desktop Flight SDK> <output directory>' >&2; exit 2; }
sdk=$(CDPATH='' cd "$1" && pwd)
mkdir -p "$2"
output=$(CDPATH='' cd "$2" && pwd)
cd "$(dirname "$0")/../.."

probe=NativeStarlingStage3DStartupProbe
printf '%s\n' '-D openfl_flight_stage3d_wgpu_preview' > "$output/preview.hxml"
export SDL_VIDEODRIVER=x11 SDL_AUDIODRIVER="${SDL_AUDIODRIVER:-dummy}"
unset WAYLAND_DISPLAY WAYLAND_SOCKET

for runtime in hl cpp; do
	build="$output/$runtime"
	node lime/tools/flight/build-flight-app.mjs "$runtime" "$sdk" test/display-smoke/src "$probe" "$build" '' "$output/preview.hxml"
	if test "$runtime" = hl; then set -- "${FLIGHT_HL_RUNTIME:-hl}" "$build/app.hl"; else set -- "$build/$probe"; fi
	for profile in sdl-glx sdl-egl winit; do
		backend=sdl
		unset SDL_VIDEO_FORCE_EGL
		if test "$profile" = sdl-egl; then export SDL_VIDEO_FORCE_EGL=1; fi
		if test "$profile" = winit; then backend=winit; fi
		mkdir -p "$build/$profile"
		log="$build/$profile.log"
		if ! OPENFL_FLIGHT_TEST_BACKEND="$backend" LD_LIBRARY_PATH="$build${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
			timeout 60 xvfb-run -a "$@" "$build/$profile" > "$log" 2>&1; then
			cat "$log" >&2
			exit 1
		fi
		printf '%s %s\n' "$runtime" "$profile"
		rg '^PASS|^startup ' "$log"
		cmp "$output/hl/sdl-glx/startup.rgba" "$build/$profile/startup.rgba"
	done
done
printf '%s\n' 'PASS Starling 2.8 presented frame matches on all six profiles'
