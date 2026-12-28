#!/bin/sh
set -eu

if [ "$#" -eq 0 ]; then
  printf '%s\n' 'Supply the native probe command and its arguments.' >&2
  exit 2
fi

work=$(mktemp -d)
mkdir "$work/storage"
probe=
cleanup() {
  if [ -n "$probe" ]; then kill "$probe" 2>/dev/null || true; fi
  rm -rf "$work"
}
trap cleanup EXIT HUP INT TERM

# The SDL cache compositor can interpolate adjacent samples by a few channel values.
desktop_pixels_match() {
  remaining=$1
  shift
  for expected do
    actual=$(printf '%.6s' "${remaining%%:*}")
    remaining=${remaining#*:}
    case "$actual" in ??????) ;; *) return 1 ;; esac
    case "$actual" in *[!0-9A-Fa-f]*) return 1 ;; esac
    for channel in 16 8 0; do
      difference=$(( (0x$actual >> channel & 255) - (0x$expected >> channel & 255) ))
      if [ "$difference" -lt -8 ] || [ "$difference" -gt 8 ]; then return 1; fi
    done
  done
}

stage_text_checksum() {
  convert "$work/frame.png" -crop 64x20+10+78 +repage rgb:- | sha256sum | cut -d ' ' -f 1
}

bitmap_shader_pixels() {
  convert "$work/frame.png" -format '%[hex:p{96,90}]:%[hex:p{108,90}]:%[hex:p{120,90}]:%[hex:p{132,90}]:%[hex:p{106,90}]' info:
}

wait_for_stage_record() {
  for _ in $(seq 1 160); do
    if grep -qxF "$1" "$work/probe.log"; then return; fi
    if ! kill -0 "$probe" 2>/dev/null; then break; fi
    sleep 0.025
  done
  cat "$work/probe.log" >&2
  printf 'The Stage did not report %s\n' "$1" >&2
  exit 1
}

click_stage() {
  xdotool mousemove --window "$window" "$1" "$2" &&
    wait_for_stage_record "OPENFL_FLIGHT_STAGE_POINTER $1 $2" &&
    xdotool mousedown 1 &&
    wait_for_stage_record "OPENFL_FLIGHT_STAGE_DOWN $1 $2" &&
    xdotool mouseup 1 || {
      cat "$work/probe.log" >&2
      exit 1
    }
}

command_blend_pixels() {
  convert "$work/frame.png" -format '%[hex:p{51,30}]:%[hex:p{53,30}]:%[hex:p{55,30}]:%[hex:p{63,30}]' info:
}

# The probe sends input through X11 even when an SDL Wayland compositor is available.
SDL_VIDEO_DRIVER=x11 "$@" "$work/storage" > "$work/probe.log" 2>&1 &
probe=$!
for _ in $(seq 1 300); do
  if grep -q '^OPENFL_FLIGHT_NATIVE_FRAME_READY$' "$work/probe.log"; then break; fi
  if ! kill -0 "$probe" 2>/dev/null; then
    cat "$work/probe.log" >&2
    exit 1
  fi
  sleep 0.05
done
if ! grep -q '^OPENFL_FLIGHT_NATIVE_FRAME_READY$' "$work/probe.log"; then
  cat "$work/probe.log" >&2
  printf '%s\n' 'The frame probe did not become ready.' >&2
  exit 1
fi

# Sample the displayed window after the GPU completes a submitted frame.
pixels_ready=false
for _ in $(seq 1 30); do
  window=$(xdotool search --onlyvisible --pid "$probe" | head -n 1)
  if [ -z "$window" ]; then
    window=$(xdotool search --onlyvisible --any --name --class \
      '^(OpenFL Flight frame smoke|Native(DesktopPointer|DisplayFrame)Smoke|PublicDesktopStageProbe)$' | head -n 1)
  fi
  if [ -z "$window" ] || ! timeout 3s import -window "$window" "$work/frame.png" 2>/dev/null; then
    if ! kill -0 "$probe" 2>/dev/null; then break; fi
    sleep 0.05
    continue
  fi
  background=$(convert "$work/frame.png" -format '%[hex:p{20,22}]' info:)
  bitmap=$(convert "$work/frame.png" -format '%[hex:p{85,28}]' info:)
  if [ "${OPENFL_FLIGHT_TEST_PUBLIC_STAGE:-}" = 1 ]; then
    bitmap_data=$(convert "$work/frame.png" -format '%[hex:p{124,28}]' info:)
    tile=$(convert "$work/frame.png" -format '%[hex:p{149,26}]' info:)
    glyphs=$(convert "$work/frame.png" -crop 64x20+10+78 +repage -colorspace gray -format '%[fx:maxima > 0.35]' info:)
    paints=$(convert "$work/frame.png" -format '%[hex:p{91,70}]:%[hex:p{103,70}]:%[hex:p{110,70}]:%[fx:p{119,70}.r > 0.75 && p{140,70}.b > 0.75]' info:)
    case "$glyphs:$paints" in 1:40CC66*:FFAA33*:111111*:1) ;; *) sleep 0.05; continue ;; esac
    filters=$(convert "$work/frame.png" -format '%[hex:p{163,85}]:%[hex:p{156,85}]:%[hex:p{178,85}]:%[fx:p{163,85}.b > 0.8 && p{163,85}.r < 0.1 && p{156,85}.b > p{178,85}.b + 0.1 && p{178,85}.b > 0.15]' info:)
    case "$filters" in *:1) ;; *) sleep 0.05; continue ;; esac
    blur_extent=$(convert "$work/frame.png" -format '%[fx:p{142,96}.b > 0.8 && abs(p{138,96}.b - p{138,96}.r) < 0.01]' info:)
    if [ "$blur_extent" != 1 ]; then sleep 0.05; continue; fi
    # Zero blur shifts the source color for DropShadowFilter. The bevel shows both edges.
    recipes=$(convert "$work/frame.png" -format '%[hex:p{79,105}]:%[hex:p{93,105}]:%[hex:p{128,105}]:%[hex:p{157,107}]:%[hex:p{164,107}]:%[hex:p{187,107}]:%[hex:p{188,107}]:%[fx:p{79,105}.r > 0.2 && p{79,105}.r < 0.36 && p{93,105}.g > 0.25 && p{128,105}.r > 0.75 && p{128,105}.g < 0.1 && p{157,107}.b > 0.75 && p{164,107}.r < 0.1 && p{187,107}.r > 0.75 && p{188,107}.r < 0.2]' info:)
    case "$recipes" in *:1) ;; *) sleep 0.05; continue ;; esac
    convolution=$(convert "$work/frame.png" -format '%[hex:p{185,107}]:%[hex:p{193,107}]' info:)
    if ! desktop_pixels_match "$convolution" 2020FF 2F2F2F; then sleep 0.05; continue; fi
    displacement=$(convert "$work/frame.png" -format '%[hex:p{47,6}]:%[hex:p{59,6}]:%[hex:p{71,6}]:%[hex:p{83,6}]:%[hex:p{95,6}]:%[hex:p{107,6}]:%[hex:p{47,10}]:%[hex:p{48,6}]:%[hex:p{118,7}]:%[hex:p{121,7}]' info:)
    # Guarded OpenFL 9.5.2 clamps every mode: 880000 880000 880000 880000 000088 000088 for the six mode cells (CLAMP,
    # COLOR, IGNORE, WRAP, COLOR then swap, swap then COLOR). That stays the stock record. Flash's edge modes are
    # asserted: CLAMP repeats the edge, COLOR substitutes A04480 (8044A0 once swapped), IGNORE keeps the undisplaced
    # 008800 and WRAP wraps onto it (agents/flight-gaps.md, Flash displacement edge modes).
    if ! desktop_pixels_match "$displacement" 880000 A04480 008800 008800 8044A0 A04480 008305 880000 008800 008800; then
      sleep 0.05
      continue
    fi
    masks=$(convert "$work/frame.png" -format '%[hex:p{17,105}]:%[hex:p{27,112}]:%[hex:p{9,46}]:%[hex:p{27,46}]' info:)
    case "$masks" in 33AA55*:111111*:FF0000*:FF0000*) ;; *) sleep 0.05; continue ;; esac
    bitmap_masks=$(convert "$work/frame.png" -format '%[hex:p{8,58}]:%[hex:p{18,58}]:%[hex:p{28,58}]:%[hex:p{38,58}]:%[hex:p{8,70}]:%[hex:p{18,70}]:%[hex:p{28,70}]:%[hex:p{38,70}]' info:)
    case "$bitmap_masks" in 55CC33*:55CC33*:55CC33*:111111*:55CC33*:3[234]6[DEF]2[123]*:111111*:111111*) ;; *) sleep 0.05; continue ;; esac
    scale9=$(convert "$work/frame.png" -format '%[hex:p{129,47}]:%[hex:p{133,47}]:%[hex:p{146,47}]:%[hex:p{150,47}]:%[hex:p{164,46}]:%[hex:p{167,47}]:%[hex:p{170,47}]' info:)
    case "$scale9" in FF4433*:44CC55*:44CC55*:3366FF*:DD8844*:FF4433*:3366FF*) ;; *) sleep 0.05; continue ;; esac
    scale9_bitmap=$(convert "$work/frame.png" -format '%[hex:p{175,48}]:%[hex:p{181,48}]:%[hex:p{192,48}]:%[hex:p{197,48}]:%[hex:p{199,48}]:%[hex:p{180,57}]' info:)
    if ! desktop_pixels_match "$scale9_bitmap" 99AA11 FF4433 FF4433 44CC55 11AA99 44CC55; then
      sleep 0.05
      continue
    fi
    scale9_gradient=$(convert "$work/frame.png" -format '%[hex:p{170,35}]:%[hex:p{195,35}]:%[hex:p{175,35}]:%[hex:p{185,35}]:%[hex:p{175,39}]:%[hex:p{185,39}]' info:)
    if ! desktop_pixels_match "$scale9_gradient" CCCC00 00CCCC DF0020 60009F 2000DF 9F0060; then
      sleep 0.05
      continue
    fi
    scale9_spread=$(convert "$work/frame.png" -format '%[hex:p{169,65}]:%[hex:p{173,65}]:%[hex:p{181,65}]:%[hex:p{189,65}]:%[hex:p{194,65}]:%[hex:p{173,69}]:%[hex:p{181,69}]:%[hex:p{189,69}]' info:)
    if ! desktop_pixels_match "$scale9_spread" CCCC00 FF0000 A70058 2800D7 00CCCC FF0000 A70058 2800D7; then
      sleep 0.05
      continue
    fi
    scale9_radial=$(convert "$work/frame.png" -format '%[hex:p{168,11}]:%[hex:p{173,11}]:%[hex:p{179,11}]:%[hex:p{187,11}]:%[hex:p{193,11}]:%[hex:p{176,17}]:%[hex:p{182,19}]' info:)
    if ! desktop_pixels_match "$scale9_radial" CCCC00 E1351F 9D3A63 4240BE 00CCCC 9E3960 5F3DA0; then
      sleep 0.05
      continue
    fi
    scale9_triangles=$(convert "$work/frame.png" -format '%[hex:p{170,78}]:%[hex:p{174,79}]:%[hex:p{195,78}]:%[hex:p{175,89}]:%[hex:p{188,89}]' info:)
    if ! desktop_pixels_match "$scale9_triangles" CCCC00 E33152 00CCCC F97318 4477EE; then
      sleep 0.05
      continue
    fi
    appearance=$(convert "$work/frame.png" -format '%[hex:p{42,105}]:%[hex:p{54,105}]:%[hex:p{67,105}]:%[hex:p{5,105}]:%[hex:p{86,105}]' info:)
    case "$appearance" in 442922*:1B0707*:682814*:682814*:682814*) ;; *) sleep 0.05; continue ;; esac
    blend_groups=$(convert "$work/frame.png" -format '%[hex:p{18,2}]:%[hex:p{68,2}]:%[hex:p{118,2}]:%[hex:p{168,2}]' info:)
    if ! desktop_pixels_match "$blend_groups" 143054 90E0FF 283649 90B0D8; then
      sleep 0.05
      continue
    fi
    normal_siblings=$(convert "$work/frame.png" -format '%[hex:p{43,2}]:%[hex:p{93,2}]' info:)
    if ! desktop_pixels_match "$normal_siblings" AA3366 AA3366; then
      sleep 0.05
      continue
    fi
    blend_backdrops=$(convert "$work/frame.png" -format '%[hex:p{18,118}]:%[hex:p{68,118}]:%[hex:p{118,118}]:%[hex:p{168,118}]:%[hex:p{175,118}]' info:)
    if ! desktop_pixels_match "$blend_backdrops" 2860A9 2861B8 102050 685048 804020; then
      sleep 0.05
      continue
    fi
    command_blend=$(command_blend_pixels)
    if ! desktop_pixels_match "$command_blend" 33DD99 AC1122 77AA22 55CC44; then
      sleep 0.05
      continue
    fi
    bitmap_subtract=$(convert "$work/frame.png" -format '%[hex:p{66,30}]' info:)
    if ! desktop_pixels_match "$bitmap_subtract" AC1122; then
      sleep 0.05
      continue
    fi
    paint=$(convert "$work/frame.png" -format '%[hex:p{112,57}]' info:)
    paint_left=$(convert "$work/frame.png" -format '%[hex:p{110,57}]' info:)
    shader_filter=$(convert "$work/frame.png" -format '%[hex:p{137,7}]:%[hex:p{137,13}]:%[hex:p{150,9}]:%[hex:p{145,5}]:%[hex:p{161,9}]' info:)
    case "$shader_filter" in 001880*:128002*:204080*:204080*:111111*) ;; *) sleep 0.05; continue ;; esac
    bitmap_shader=$(bitmap_shader_pixels)
    case "$bitmap_shader" in FF0000*:0000FF*:00CC44*:00CC44*:F08000*) ;; *) sleep 0.05; continue ;; esac
    if [ "${OPENFL_FLIGHT_TEST_BACKEND:-}" = sdl ]; then
      stage3d=$(convert "$work/frame.png" -format '%[hex:p{41,52}]:%[hex:p{40,52}]:%[hex:p{41,51}]:%[hex:p{44,56}]' info:)
      case "$stage3d" in FF00FF*:111111*:111111*:FF00FF*) ;; *) sleep 0.05; continue ;; esac
    fi
    case "$paint:$paint_left" in 605020*:111111*) ;; *) sleep 0.05; continue ;; esac
  else
    bitmap_data=994010
    tile=2255CC
  fi
  if [ -n "${OPENFL_FLIGHT_TEST_BACKEND:-}" ]; then
    dimensions=$(identify -format '%wx%h' "$work/frame.png")
    grown_area=$(convert "$work/frame.png" -format '%[hex:p{181,105}]' info:)
    case "$dimensions:$grown_area" in 200x120:111111*) ;; *) sleep 0.05; continue ;; esac
  fi
  case "$background:$bitmap:$bitmap_data:$tile" in
    111111*:29A86F*:994010*:2255CC*) pixels_ready=true; break ;;
  esac
  sleep 0.05
done
if [ "$pixels_ready" = false ]; then
  cat "$work/probe.log" >&2
  printf 'Unexpected presented pixels: background=%s display object=%s BitmapData=%s tile=%s Stage3D=%s shader fill=%s shader edge=%s dimensions=%s resized pixel=%s glyphs=%s mixed paints=%s filtered pixels=%s filter recipes=%s vector mask=%s bitmap masks=%s inherited appearance=%s\n' \
    "${background:-}" "${bitmap:-}" "${bitmap_data:-}" "${tile:-}" "${stage3d:-}" "${paint:-}" "${paint_left:-}" "${dimensions:-}" "${grown_area:-}" "${glyphs:-}" "${paints:-}" "${filters:-}" "${recipes:-}" "${masks:-}" "${bitmap_masks:-}" "${appearance:-}" >&2
  printf 'Displacement pixels %s\n' "${displacement:-}" >&2
  printf 'Blend group pixels %s\n' "${blend_groups:-}" >&2
  printf 'Backdrop and layer mask pixels %s\n' "${blend_backdrops:-}" >&2
  printf 'Graphics command backdrop pixels %s\n' "${command_blend:-}" >&2
  printf 'Subtract Bitmap pixel %s\n' "${bitmap_subtract:-}" >&2
  printf 'ShaderFilter pixels %s\n' "${shader_filter:-}" >&2
  printf 'Bitmap shader pixels %s\n' "${bitmap_shader:-}" >&2
  printf 'scale9Grid pixels %s\n' "${scale9:-}" >&2
  printf 'Convolution edge and bias check %s\n' "${convolution:-}" >&2
  printf 'scale9Grid bitmap fill pixels %s\n' "${scale9_bitmap:-}" >&2
  printf 'scale9Grid linear gradient pixels %s\n' "${scale9_gradient:-}" >&2
  printf 'scale9Grid repeat and reflect gradient pixels %s\n' "${scale9_spread:-}" >&2
  printf 'scale9Grid radial gradient pixels %s\n' "${scale9_radial:-}" >&2
  printf 'scale9Grid triangle pixels %s\n' "${scale9_triangles:-}" >&2
  printf 'Blur extent check %s\n' "${blur_extent:-}" >&2
  exit 1
fi

if [ -n "${OPENFL_FLIGHT_TEST_BACKEND:-}" ]; then
  if [ "${OPENFL_FLIGHT_TEST_PUBLIC_STAGE:-}" = 1 ]; then
    fill_low=$(convert "$work/frame.png" -format '%[hex:p{69,47}]' info:)
    if [ "$(convert "$work/frame.png" -format '%[fx:p{69,47}.r > 0.25 && p{69,47}.b > 0.25]' info:)" != 1 ]; then
      printf 'Expected a smooth Graphics bitmap fill on desktop LOW, found %s\n' "$fill_low" >&2
      exit 1
    fi
    text_low=$(stage_text_checksum)
    xdotool windowfocus "$window"
    click_stage 163 85
    # A renderer callback follows scene submission. X11 can still show the preceding frame.
    wait_for_stage_record 'OPENFL_FLIGHT_STAGE_DRAWN 163 85'
    restored=
    moved_mask=
    for _ in $(seq 1 30); do
      if ! kill -0 "$probe" 2>/dev/null; then break; fi
      if ! timeout 3s import -window "$window" "$work/frame.png" 2>/dev/null; then sleep 0.05; continue; fi
      restored=$(convert "$work/frame.png" -format '%[hex:p{163,85}]:%[hex:p{156,85}]' info:)
      moved_mask=$(convert "$work/frame.png" -format '%[hex:p{17,105}]:%[hex:p{22,106}]:%[hex:p{30,105}]' info:)
      smoothed=$(convert "$work/frame.png" -format '%[hex:p{9,46}]:%[hex:p{27,46}]:%[fx:p{9,46}.r>0.25 && p{9,46}.b>0.25 && p{27,46}.r>0.25 && p{27,46}.b>0.25]' info:)
      updated_appearance=$(convert "$work/frame.png" -format '%[hex:p{42,105}]:%[hex:p{54,105}]:%[hex:p{67,105}]:%[hex:p{5,105}]:%[hex:p{86,105}]' info:)
      updated_displacement=$(convert "$work/frame.png" -format '%[hex:p{47,6}]:%[hex:p{59,6}]:%[hex:p{60,6}]:%[hex:p{47,10}]:%[hex:p{118,7}]:%[hex:p{121,7}]' info:)
      if ! desktop_pixels_match "$updated_displacement" 008503 008503 000088 008305 008800 008800; then
        sleep 0.05
        continue
      fi
      updated_shader_filter=$(convert "$work/frame.png" -format '%[hex:p{137,7}]:%[hex:p{137,13}]' info:)
      case "$updated_shader_filter" in 003280*:128002*) ;; *) sleep 0.05; continue ;; esac
      bitmap_shader=$(bitmap_shader_pixels)
      case "$bitmap_shader" in 00CC44*:0000FF*:00CC44*:00CC44*:F08000*) ;; *) sleep 0.05; continue ;; esac
      case "$restored:$moved_mask:$smoothed:$updated_appearance" in FF0000*:111111*:111111*:33AA55*:111111*:*:1:AA6655*:AA7777*:602814*:602814*:602814*) break ;; esac
      sleep 0.05
    done
    case "$restored:$moved_mask:${smoothed:-}:${updated_appearance:-}" in
      FF0000*:111111*:111111*:33AA55*:111111*:*:1:AA6655*:AA7777*:602814*:602814*:602814*) ;;
      *) cat "$work/probe.log" >&2; printf 'Filter removal, mask movement, linear sampling, and the appearance change produced pixels %s, %s, %s, and %s\n' "$restored" "$moved_mask" "${smoothed:-}" "${updated_appearance:-}" >&2; exit 1 ;;
    esac
    convolution_update=$(convert "$work/frame.png" -format '%[fx:p{187,107}.r > 0.55 && p{187,107}.r < 0.7]' info:)
    if [ "$convolution_update" != 1 ]; then
      printf '%s\n' 'Changing the convolution divisor did not update the cached stripe.' >&2
      exit 1
    fi
    command_blend=$(command_blend_pixels)
    if ! desktop_pixels_match "$command_blend" 33DD99 AC1122 77AA22 55CC44; then
      printf 'Cached Graphics command backdrop pixels %s\n' "$command_blend" >&2
      exit 1
    fi
    fill_high=$(convert "$work/frame.png" -format '%[hex:p{69,47}]' info:)
    if [ "$fill_high" != "$fill_low" ] || [ "$(stage_text_checksum)" != "$text_low" ]; then
      printf 'Stage quality changed the desktop Graphics bitmap fill or TextField pixels. Fill samples were %s and %s.\n' "$fill_low" "$fill_high" >&2
      exit 1
    fi
    if ! desktop_pixels_match "${updated_displacement:-}" 008503 008503 000088 008305 008800 008800; then
      cat "$work/probe.log" >&2
      printf 'Updating the displacement map produced pixels %s\n' "${updated_displacement:-}" >&2
      exit 1
    fi
    case "${updated_shader_filter:-}" in
      003280*:128002*) ;;
      *) cat "$work/probe.log" >&2; printf 'Updating the shader input produced pixels %s\n' "${updated_shader_filter:-}" >&2; exit 1 ;;
    esac
    case "$bitmap_shader" in
      00CC44*:0000FF*:00CC44*:00CC44*:F08000*) ;;
      *) printf 'Clearing the inherited Bitmap shader produced pixels %s\n' "$bitmap_shader" >&2; exit 1 ;;
    esac
    click_stage 28 114
    wait_for_stage_record 'OPENFL_FLIGHT_STAGE_DRAWN 28 114'
    unmasked=
    for _ in $(seq 1 30); do
      if ! kill -0 "$probe" 2>/dev/null; then break; fi
      if ! timeout 3s import -window "$window" "$work/frame.png" 2>/dev/null; then sleep 0.05; continue; fi
      unmasked=$(convert "$work/frame.png" -format '%[hex:p{17,105}]:%[hex:p{22,105}]:%[hex:p{30,114}]' info:)
      bitmap_shader=$(bitmap_shader_pixels)
      case "$bitmap_shader" in FFFF00*:FFFF00*:00CC44*:00CC44*:FFFF00*) ;; *) sleep 0.05; continue ;; esac
      case "$unmasked" in 33AA55*:DD3311*:111111*) break ;; esac
      sleep 0.05
    done
    case "$unmasked" in
      33AA55*:DD3311*:111111*) ;;
      *) cat "$work/probe.log" >&2; printf 'Removing the mask produced pixels %s\n' "$unmasked" >&2; exit 1 ;;
    esac
    case "$bitmap_shader" in
      FFFF00*:FFFF00*:00CC44*:00CC44*:FFFF00*) ;;
      *) printf 'Restoring the inherited Bitmap shader produced pixels %s\n' "$bitmap_shader" >&2; exit 1 ;;
    esac
    command_blend=$(command_blend_pixels)
    if ! desktop_pixels_match "$command_blend" 331177 331177 331177 111111; then
      printf 'Cleared Graphics command backdrop pixels %s\n' "$command_blend" >&2
      exit 1
    fi
    click_stage 85 28
  else
    # X11 represents one detent as a scroll-button press. Winit treats both
    # edges of a synthetic scroll-button click as separate wheel events.
    xdotool mousemove --window "$window" 85 28 click 1 mousedown 4
  fi
else
  xdotool mousemove --window "$window" 85 28 mousedown 1
fi
status=0
wait "$probe" || status=$?
probe=
# The public Stage probe ends through NativeApplication.exit(29), which ends the process with that code as stock Lime does.
expected=0
if [ "${OPENFL_FLIGHT_TEST_PUBLIC_STAGE:-}" = 1 ]; then expected=29; fi
if [ "$status" != "$expected" ] || { [ "$expected" = 29 ] && ! grep -q '^PASS public desktop Stage' "$work/probe.log"; }; then
  cat "$work/probe.log" >&2
  printf 'The probe exited with %s, expected %s\n' "$status" "$expected" >&2
  exit 1
fi
if [ -n "${OPENFL_FLIGHT_TEST_BACKEND:-}" ] && [ "${OPENFL_FLIGHT_TEST_PUBLIC_STAGE:-}" != 1 ]; then
  xdotool mouseup 4
fi
cat "$work/probe.log"
