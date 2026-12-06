#!/bin/sh
set -eu

ready=OPENFL_CAIRO_STAGE_READY
neutral=false
reparented=false
case "${1:-}" in
  --cache) ready=OPENFL_CAIRO_CACHE_READY; shift ;;
  --bitmap-cache) ready=OPENFL_CAIRO_BITMAP_CACHE_READY; shift ;;
  --redraw) ready=OPENFL_CAIRO_REDRAW_READY; shift ;;
  --filters) ready=OPENFL_CAIRO_FILTER_READY; shift ;;
  --tinted-filters) ready=OPENFL_CAIRO_TINTED_FILTER_READY; shift ;;
  --bevel) ready=OPENFL_CAIRO_BEVEL_READY; shift ;;
  --neutral-bevel) ready=OPENFL_CAIRO_BEVEL_READY; neutral=true; shift; set -- "$@" --neutral ;;
  --glow-shadow) ready=OPENFL_CAIRO_GLOW_SHADOW_READY; shift ;;
  --neutral-glow-shadow) ready=OPENFL_CAIRO_GLOW_SHADOW_READY; neutral=true; shift; set -- "$@" --neutral ;;
  --convolution) ready=OPENFL_CAIRO_CONVOLUTION_READY; shift ;;
  --neutral-convolution) ready=OPENFL_CAIRO_CONVOLUTION_READY; neutral=true; shift; set -- "$@" --neutral ;;
  --displacement) ready=OPENFL_CAIRO_DISPLACEMENT_READY; shift ;;
  --neutral-displacement) ready=OPENFL_CAIRO_DISPLACEMENT_READY; neutral=true; shift; set -- "$@" --neutral ;;
  --button) ready=OPENFL_CAIRO_BUTTON_READY; shift ;;
  --shared-button) ready=OPENFL_CAIRO_SHARED_BUTTON_READY; shift ;;
  --reparented-button) ready=OPENFL_CAIRO_SHARED_BUTTON_READY; reparented=true; shift; set -- "$@" --reparent ;;
  --cached-button) ready=OPENFL_CAIRO_CACHED_BUTTON_READY; shift ;;
  --neutral-cached-button) ready=OPENFL_CAIRO_CACHED_BUTTON_READY; neutral=true; shift; set -- "$@" --neutral ;;
  --tilemap) ready=OPENFL_CAIRO_TILEMAP_READY; shift ;;
  --tile-cache) ready=OPENFL_CAIRO_TILE_CACHE_READY; shift ;;
  --tile-colors) ready=OPENFL_CAIRO_TILE_COLOR_READY; shift ;;
  --neutral-tile-colors) ready=OPENFL_CAIRO_TILE_COLOR_READY; neutral=true; shift; set -- "$@" --neutral ;;
  --text) ready=OPENFL_CAIRO_TEXT_READY; shift ;;
  --opaque-background) ready=OPENFL_CAIRO_OPAQUE_BACKGROUND_READY; shift ;;
  --color-transform) ready=OPENFL_CAIRO_COLOR_TRANSFORM_READY; shift ;;
  --inactive-content) ready=OPENFL_CAIRO_INACTIVE_CONTENT_READY; shift ;;
  --custom-filter) ready=OPENFL_CAIRO_CUSTOM_FILTER_READY; shift ;;
  --shader) ready=OPENFL_CAIRO_SHADER_READY; shift ;;
  --static-text) ready=OPENFL_STATIC_TEXT_READY; shift ;;
  --clip-blend) ready=OPENFL_CAIRO_CLIP_BLEND_READY; shift ;;
esac

work=$(mktemp -d)
probe=
cleanup() {
  if [ -n "$probe" ]; then
    kill -KILL "$probe" 2>/dev/null || true
    wait "$probe" 2>/dev/null || true
  fi
  rm -rf "$work"
}
trap cleanup EXIT

SDL_VIDEO_DRIVER=x11 "$@" "$work" > "$work/probe.log" 2>&1 &
probe=$!

for _ in $(seq 1 150); do
  if rg -Fxq "$ready" "$work/probe.log"; then break; fi
  if ! kill -0 "$probe" 2>/dev/null; then break; fi
  sleep 0.04
done
if ! rg -Fxq "$ready" "$work/probe.log"; then
  cat "$work/probe.log" >&2
  exit 1
fi

find_window() {
  for id in $(xdotool search --onlyvisible --pid "$probe"); do
    if [ "$(xdotool getwindowname "$id")" = "OpenFL Cairo $1" ]; then
      printf '%s\n' "$id"
      return
    fi
  done
  printf 'Could not find the Cairo %s window.\n' "$1" >&2
  return 1
}

check_window() {
  window=$(find_window "$1")
  import -window "$window" "$work/frame.png"
  size=$(identify -format '%wx%h' "$work/frame.png")
  convert "$work/frame.png" -depth 8 RGB:"$work/frame.rgb"
  actual=$(sha256sum "$work/frame.rgb" | cut -d ' ' -f 1)
  if [ "$size" != "$2" ] || [ "$actual" != "$3" ]; then
    printf 'Cairo %s frame differs from %s. Size %s, SHA-256 %s.\n' "$1" "${4:-OpenFL 9.5.2}" "$size" "$actual" >&2
    exit 1
  fi
}

check_text_window() {
  window=$(find_window text)
  import -window "$window" "$work/frame.png"
  if [ "$(identify -format '%wx%h' "$work/frame.png")" != 112x66 ]; then
    printf 'Unexpected Cairo text window size.\n' >&2
    exit 1
  fi
  convert "$work/frame.png" -depth 8 RGB:"$work/frame.rgb"
  python3 - "$work/frame.rgb" <<'PY'
import sys
from pathlib import Path

pixels = Path(sys.argv[1]).read_bytes()


def pixel(x, y):
    offset = (y * 112 + x) * 3
    return tuple(pixels[offset:offset + 3])


samples = {
    (12, 20): (36, 55, 82),
    (66, 9): (70, 96, 120),
    (77, 40): (226, 240, 217),
    (17, 42): (204, 51, 102),
    (15, 54): (81, 138, 56),
}
for point, expected in samples.items():
    if pixel(*point) != expected:
        raise SystemExit(f"Unexpected Cairo text pixel {point}. Expected {expected}, got {pixel(*point)}.")

blue = red = selected = 0
for y in range(11, 39):
    for x in range(15, 98):
        r, g, b = pixel(x, y)
        blue += b > r + 30 and b > g + 30
        red += r > g + 50 and r > b + 50
        if 28 <= x <= 58:
            selected += max(r, g, b) < 30 or (r < 170 and g > 170 and b > 200)
if blue < 25 or red < 45 or selected < 100:
    raise SystemExit(f"Cairo text is missing a format run or selection. Counts {blue}, {red}, {selected}.")
PY
}

# The marker can arrive before the current frame is presented.
sleep 0.15
case "$ready" in
  OPENFL_CAIRO_CLIP_BLEND_READY)
    check_window 'clip blend' 58x44 04997b3a458c15a2820b66d7fb00dcac3dd081a00bb84994e15f3487852f83a4
    printf 'PASS Cairo Stage and BitmapData.draw blend modes after scroll rectangles and masks\n'
    ;;
  OPENFL_STATIC_TEXT_READY)
    check_window 'static text' 64x48 9d6f970cc9e2556ba1719b1942322ab1439b24d8e54674d2b797b066c6229652
    printf 'PASS StaticText authored glyph outlines, masks and display pixels\n'
    ;;
  OPENFL_CAIRO_SHADER_READY)
    check_window shader 96x42 d71c3075a09b86c9993bea98fa11615fd8ca9893f33a436b39a94554e454f6aa
    printf 'PASS Cairo Stage and BitmapData.draw callbacks and pixels with active shaders\n'
    ;;
  OPENFL_CAIRO_CACHE_READY)
    check_window 'cached render event' 128x64 1d9c350ac5e6f4db61ba9552e0854593d418f3f8c789f333c3665cb8d3cfe5ba
    printf 'PASS Cairo cached Stage callbacks and pixels\n'
    ;;
  OPENFL_CAIRO_BITMAP_CACHE_READY)
    check_window 'bitmap cache' 64x48 5ccd9ce2d9944ea28729b668f53a02da21d46bd3887e283b504003290a9e7686
    printf 'PASS nested Cairo Bitmap cache callbacks and pixels\n'
    ;;
  OPENFL_CAIRO_REDRAW_READY)
    check_window 'redraw' 72x56 62c42e7c20cfc1b2b9e3db69d6412857c726785865615eb51b9968c6282a9857
    printf 'PASS Cairo redraw scheduling and pixels\n'
    ;;
  OPENFL_CAIRO_FILTER_READY)
    check_window 'filters' 190x68 8533bcf541839922e08f120e261e00face3100213322eb353f531706c6e126b7
    printf 'PASS Cairo blur, glow, and drop-shadow pixels\n'
    ;;
  OPENFL_CAIRO_TINTED_FILTER_READY)
    check_window 'tinted filters' 190x68 0e7ca85c263e2644ffb51026493dca752704562dd779101c16df840358e2eb60
    printf 'PASS Cairo tinted glow and drop-shadow pixels\n'
    ;;
  OPENFL_CAIRO_BEVEL_READY)
    if [ "$neutral" = true ]; then
      check_window bevel 138x52 2ab6c0f89a6bba8053afd6467bc60888fea47505990df4630518020bec97c29f
      printf 'PASS Cairo neutral bevel pixels\n'
    else
      check_window bevel 138x52 3ba743491dcc3d0eba6f0482d31551763a09de287871f82604c45fdb90c5fdbb 'Flight desktop bevel'
      printf 'PASS Cairo bevel modes and nested cache invalidation\n'
    fi
    ;;
  OPENFL_CAIRO_GLOW_SHADOW_READY)
    if [ "$neutral" = true ]; then
      check_window 'glow and shadow' 150x54 48aae970b88b3964adc9699c6a84106e9b9b2b88cbb7fec84d1795c1c653aed6
      printf 'PASS Cairo neutral glow and shadow pixels\n'
    else
      check_window 'glow and shadow' 150x54 8a9875c888581ff3e6ce15fcf88aa508c159f27602cb239cdc90c852bbbfcd01 'Flight desktop glow and shadow'
      printf 'PASS Cairo inner, knockout and hidden-source effects\n'
    fi
    ;;
  OPENFL_CAIRO_CONVOLUTION_READY)
    if [ "$neutral" = true ]; then
      check_window convolution 80x52 9e954478109d63d2a554ddb24768172c4f0cb33a9f3cc37e3a9f9b27dfd2ac76
      printf 'PASS Cairo neutral convolution pixels\n'
    else
      check_window convolution 80x52 18413343f5b628d2b4dc6eb1cc7da1d0279792b86d262fcd944c3d49ca3919e1 'Flight desktop convolution'
      printf 'PASS Cairo convolution pixels and nested cache invalidation\n'
    fi
    ;;
  OPENFL_CAIRO_DISPLACEMENT_READY)
    if [ "$neutral" = true ]; then
      check_window displacement 106x42 706b971c3035f972daef12008e6140bb5f52d9fa0ed8ccc3854834fe639410ca
      printf 'PASS Cairo neutral displacement pixels\n'
    else
      check_window displacement 106x42 0c1c5fd99ba629c3469d24bb84aa8220fa3f615edecdb9418193b685b325f83d 'Flight desktop displacement'
      printf 'PASS Cairo displacement modes and nested cache invalidation\n'
    fi
    ;;
  OPENFL_CAIRO_BUTTON_READY)
    check_window 'button' 64x48 86b98faf46c6a24ef00886792becaf6078ff00a3c60631109a16892177a5f742
    printf 'PASS Cairo SimpleButton Stage callbacks and pixels\n'
    ;;
  OPENFL_CAIRO_SHARED_BUTTON_READY)
    if [ "$reparented" = true ]; then
      check_window 'shared button' 66x36 0285de53bf6eebba5a9f5d4c22fe7dc44514d2513dd0f3254aadc306bda32ee2
    else
      check_window 'shared button' 66x36 b3ae211d19f65983591e6fa2b0874d180b7d93d850230b96c0bf8867ec99dcb3
    fi
    printf 'PASS Cairo shared SimpleButton state callbacks, matrices and pixels\n'
    ;;
  OPENFL_CAIRO_CACHED_BUTTON_READY)
    if [ "$neutral" = true ]; then
      check_window 'cached button' 56x42 5e4a29fd4a6f74e79e1a9918fc46d921835610383a14592fca8be33ebe710b7e
      printf 'PASS Cairo cacheAsBitmap SimpleButton pixels\n'
    else
      check_window 'cached button' 56x42 61588255cbc6289ebc18f7158924fdf35f2cbe7cafc1b433b874545d49645aa4 'Flight desktop filtered button'
      printf 'PASS Cairo filtered SimpleButton callbacks and pixels\n'
    fi
    ;;
  OPENFL_CAIRO_TILEMAP_READY)
    check_window 'tilemap' 72x54 bd5e4609bd3f359b2f2b4a184c4881d2f075937f2ca1b3a83025c5b834918994
    printf 'PASS Cairo Tilemap Stage callbacks and pixels\n'
    ;;
  OPENFL_CAIRO_TILE_CACHE_READY)
    check_window 'tile cache' 68x42 94034040988cd353f5ca0211493bd9a90d9c0dc4bfd0b88eb2731bd4071b88a6
    printf 'PASS Cairo Tilemap cache reuse and live updates\n'
    ;;
  OPENFL_CAIRO_TILE_COLOR_READY)
    if [ "$neutral" = true ]; then
      check_window 'tile colors' 65x39 8995716ab36aa73016f410e0a9ac895f501b3d2e5ecbb378bdecf555d7d92c3e
      printf 'PASS Cairo neutral Tilemap color pixels\n'
    else
      check_window 'tile colors' 65x39 7f74c95978192ce781289eda6323e06001cf71a8047f748d1662a961f8922fbb 'Flight desktop Tilemap colors'
      printf 'PASS Cairo Tilemap color transforms and callbacks\n'
    fi
    ;;
  OPENFL_CAIRO_TEXT_READY)
    check_text_window
    printf 'PASS Cairo TextField Stage callbacks and pixels\n'
    ;;
  OPENFL_CAIRO_OPAQUE_BACKGROUND_READY)
    check_window 'opaque background' 96x64 901fb7c21c8721b05940ff774e07c2b64b3fccc2c27f5b150bac519f6086ec44
    printf 'PASS Cairo opaque backgrounds and Stage redraws\n'
    ;;
  OPENFL_CAIRO_COLOR_TRANSFORM_READY)
    check_window 'color transform' 114x68 5dabc4bdbe169fb5d0fbb7fb32761ca81cd2e3cf5e47dc5f4dea99c931c2f8d2
    printf 'PASS Cairo color transforms and cache callbacks\n'
    ;;
  OPENFL_CAIRO_INACTIVE_CONTENT_READY)
    check_window 'inactive content' 64x42 b31a75979a53eb2625a2f914b457327a2198c18a7be19853c711c58ca347d558
    printf 'PASS Cairo mixed inactive content and live color-matrix caches\n'
    ;;
  OPENFL_CAIRO_CUSTOM_FILTER_READY)
    check_window 'custom filter' 38x30 2e6cc7dcfa92af189a748a2e67069a0c0f7b309adb171b82b6783c2cf21e95dd
    printf 'PASS Cairo custom bitmap filter callbacks and nested cache invalidation\n'
    ;;
  *)
    check_window primary 100x72 f0193960c80db95f10f735500c442305286332f92303a8cc6bd80d1898251670
    check_window secondary 108x76 12771802a34eee3fd01b40bc7521b33ce28e6beff679420e61830acdf77fc446
    printf 'PASS primary and secondary Cairo Stage pixels\n'
    ;;
esac
