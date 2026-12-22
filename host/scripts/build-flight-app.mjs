import { spawnSync } from 'node:child_process';
import { cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { flightPackageVersion } from './flight-pin.mjs';
import { prepareFlightRuntimeMacro } from './stage-flight-runtime-file.mjs';

const [target, packagePath, sourcePath, main, outputPath, assetsPath, projectHxml, frontend = 'openfl'] = process.argv.slice(2);
if (!['web', 'hl', 'cpp'].includes(target) || !packagePath || !sourcePath || !main || !outputPath) {
  throw new Error('Usage: node host/scripts/build-flight-app.mjs <web|hl|cpp> <extracted Flight package> <source dir> <Main> <output dir> [assets dir] [project HXML] [openfl|lime]');
}
if (frontend !== 'openfl' && (frontend !== 'lime' || target !== 'web')) {
  throw new Error('The Lime frontend currently supports web builds.');
}
// The flighthost library root (host/ in the openfl-flight repository).
const root = path.resolve(import.meta.dirname, '..');
// The OpenFL frontend's sources: OPENFL_FLIGHT_ROOT, the openfl/ library beside host/, or the installed openfl-flight haxelib.
function openflSource() {
  const sibling = path.join(root, '../openfl');
  if (process.env.OPENFL_FLIGHT_ROOT) return path.join(path.resolve(process.env.OPENFL_FLIGHT_ROOT), 'src');
  if (existsSync(path.join(sibling, 'haxelib.json'))) return path.join(sibling, 'src');
  const result = spawnSync('haxelib', ['libpath', 'openfl-flight'], { encoding: 'utf8' });
  if (result.status !== 0) throw new Error('Cannot locate openfl-flight: set OPENFL_FLIGHT_ROOT or install the openfl-flight haxelib');
  return path.join(result.stdout.trim(), 'src');
}
const flight = path.resolve(packagePath);
const output = path.resolve(outputPath);
const manifest = JSON.parse(readFileSync(path.join(flight, 'haxelib.json'), 'utf8'));
if (manifest.name !== 'flight' || manifest.version !== flightPackageVersion) throw new Error(`Use the pinned Flight ${flightPackageVersion} package`);
const provenance = JSON.parse(readFileSync(path.join(flight, 'generated/externs/provenance.json'), 'utf8'));
if (target !== 'web' && !provenance.nativeHost?.defines?.includes('FLIGHT_HOST_WINIT')) {
  throw new Error('Use the Flight desktop package for native builds');
}

const args = [
  ...(projectHxml ? [path.resolve(projectHxml)] : []),
  ...(frontend === 'openfl' ? ['-cp', openflSource(), '-D', 'openfl=9.5.2'] : []),
  '-cp', path.join(root, 'src'), '-cp', path.resolve(sourcePath), '-cp', path.join(flight, 'lib'),
  '--macro', 'flight_hx.Package.configure()', '-D', `flight=${flightPackageVersion}`,
  '-main', main, '-dce', 'full',
];
mkdirSync(output, { recursive: true });
const compilerDirectory = mkdtempSync(path.join(os.tmpdir(), 'openfl-app-'));
try {
  if (target === 'web') {
    const entry = path.join(compilerDirectory, 'entry.mjs');
    if (projectHxml || frontend === 'lime') args.push('-cp', path.join(flight, 'tools/esm'));
    args.push('-D', 'html5', '-D', 'flight_esm', '-D', 'js-enums-as-arrays');
    if (frontend === 'openfl') args.push('--macro', 'openfl.utils._internal.ExtraParamsMacro.configureFlightWeb()');
    args.push('--macro', 'flighthost.FlightEsmGenerator.configure()', '-js', entry);
    run(process.env.HAXE_COMMAND ?? 'haxe', args, projectHxml ? process.cwd() : compilerDirectory);
    run(process.execPath, [path.join(root, 'scripts/bundle-flight-html5.mjs'), entry, path.join(output, 'app.mjs')], compilerDirectory);
    writeFileSync(path.join(output, 'index.html'), '<!doctype html>\n<meta charset="utf-8">\n<title>OpenFL app</title>\n<body><script type="module" src="./app.mjs"></script></body>\n');
  } else {
    args.push('-D', 'desktop', '-D', 'openfl_flight_native_host',
      '--macro', 'openfl.utils._internal.FlixelBitmapTextMacro.configure()');
    const nativeRuntime = process.env.HAXEFLIXEL_NATIVE_RUNTIME_ROOT;
    const runtimeMacro = nativeRuntime ? path.join(nativeRuntime, 'haxe') : compilerDirectory;
    if (!nativeRuntime) prepareFlightRuntimeMacro(flight, runtimeMacro);
    args.push('-cp', runtimeMacro);
    const flightHeader = path.join(flight, 'native/include/flight_ffi.h');
    const flightApi = existsSync(flightHeader) ? readFileSync(flightHeader, 'utf8') : '';
    if (existsSync(path.join(flight, 'native/include/openfl_desktop_text.h')) && flightApi.includes('flight_get_font_metrics('))
      args.push('-D', 'openfl_flight_desktop_font_vertical_metrics');
    const audioHeader = path.join(flight, 'native/include/openfl_desktop_audio.h');
    if (existsSync(audioHeader)) {
      args.push('-D', 'openfl_flight_desktop_audio');
      if (readFileSync(audioHeader, 'utf8').includes('openfl_desktop_audio_set_suspended('))
        args.push('-D', 'openfl_flight_desktop_audio_suspend');
    }
    const samplesHeader = path.join(flight, 'native/include/openfl_desktop_audio_samples.h');
    if (existsSync(samplesHeader)) {
      args.push('-D', 'openfl_flight_desktop_audio_samples');
      const samplesApi = readFileSync(samplesHeader, 'utf8');
      if (samplesApi.includes('openfl_desktop_audio_samples_set_direct_filter('))
        args.push('-D', 'openfl_flight_desktop_audio_direct_filter');
      if (samplesApi.includes('openfl_desktop_audio_aux_configure_echo('))
        args.push('-D', 'openfl_flight_desktop_audio_aux_echo');
      if (samplesApi.includes('openfl_desktop_audio_samples_set_auxiliary_send('))
        args.push('-D', 'openfl_flight_desktop_audio_filtered_sends');
    }
    const bitmapHeader = path.join(flight, 'native/include/openfl_desktop_bitmap.h');
    if (existsSync(bitmapHeader)) {
      const bitmapApi = readFileSync(bitmapHeader, 'utf8');
      if (bitmapApi.includes('openfl_desktop_bitmap_version('))
        args.push('-D', 'openfl_flight_desktop_bitmap_version');
    }
    if (existsSync(path.join(flight, 'native/include/openfl_desktop_dialog.h')))
      args.push('-D', 'openfl_flight_desktop_dialog');
    const filtersHeader = path.join(flight, 'native/include/openfl_desktop_filters.h');
    if (existsSync(filtersHeader)) {
      args.push('-D', 'openfl_flight_desktop_filters');
      // Stage filter passes run as Flight custom shader effects (GL; WGPU opts in with
      // openfl_flight_desktop_filter_effects_wgpu). openfl_flight_desktop_filters_runner keeps the runner's passes.
      if (readFileSync(filtersHeader, 'utf8').includes('openfl_desktop_filters_effect(')
          && !(projectHxml && existsSync(projectHxml) && readFileSync(projectHxml, 'utf8').includes('openfl_flight_desktop_filters_runner')))
        args.push('-D', 'openfl_flight_desktop_filter_effects');
    }
    const compressionHeader = path.join(flight, 'native/include/openfl_compression.h');
    if (existsSync(compressionHeader)) {
      args.push('-D', 'openfl_flight_desktop_compression');
      const compressionApi = readFileSync(compressionHeader, 'utf8');
      if (compressionApi.includes('openfl_compression_decode_lime_zlib('))
        args.push('-D', 'openfl_flight_desktop_lime_zlib');
      if (compressionApi.includes('openfl_compression_decode_raw_deflate('))
        args.push('-D', 'openfl_flight_desktop_checked_raw_deflate');
    }
    if (process.platform !== 'win32' && flightApi.includes('flight_spawn_native_shell_process('))
      args.push('-D', 'openfl_flight_desktop_process');
    if (existsSync(path.join(flight, 'native/include/openfl_desktop_input.h')))
      args.push('-D', 'openfl_flight_desktop_input');
    const videoHeader = path.join(flight, 'native/include/openfl_desktop_video.h');
    if (existsSync(videoHeader)) {
      args.push('-D', 'openfl_flight_desktop_video');
      if (readFileSync(videoHeader, 'utf8').includes('openfl_desktop_video_playback_info('))
        args.push('-D', 'openfl_flight_desktop_video_info');
    }
    args.push('--macro', `openfl.utils._internal.ExtraParamsMacro.configureFlightDesktopStage3D(${JSON.stringify(flight)})`);
    const gamepadHeader = path.join(flight, 'native/include/openfl_desktop_gamepad.h');
    if (existsSync(gamepadHeader)) {
      args.push('-D', 'openfl_flight_desktop_gamepad');
      const gamepadApi = readFileSync(gamepadHeader, 'utf8');
      if (gamepadApi.includes('openfl_read_desktop_joystick('))
        args.push('-D', 'openfl_flight_desktop_joystick');
      if (gamepadApi.includes('openfl_attach_desktop_gamepad(FlightSdlServiceHost'))
        args.push('-D', 'openfl_flight_desktop_gamepad_service');
      if (gamepadApi.includes('openfl_desktop_gamepad_control('))
        args.push('-D', 'openfl_flight_desktop_gamepad_control');
    }
    const keyboardHeader = path.join(flight, 'native/include/openfl_desktop_keyboard.h');
    if (existsSync(keyboardHeader)) {
      args.push('-D', 'openfl_flight_desktop_keyboard');
      if (readFileSync(keyboardHeader, 'utf8').includes('openfl_desktop_keyboard_set_text_input('))
        args.push('-D', 'openfl_flight_desktop_keyboard_text_input');
    }
    if (flightApi.includes('flight_get_sdl_service_user_folder('))
      args.push('-D', 'openfl_flight_desktop_locale');
    const sceneHeader = path.join(flight, 'native/include/openfl_desktop_scene.h');
    if (existsSync(sceneHeader)) {
      args.push('-D', 'openfl_flight_desktop_scene');
      const sceneAbi = readFileSync(sceneHeader, 'utf8');
      if (sceneAbi.includes('openfl_desktop_render_event_draw('))
        args.push('-D', 'openfl_flight_desktop_render_events');
      if (sceneAbi.includes('openfl_desktop_render_event_draw_cached('))
        args.push('-D', 'openfl_flight_desktop_cached_render_events');
      if (sceneAbi.includes('openfl_desktop_render_shader_program('))
        args.push('-D', 'openfl_flight_desktop_render_shaders');
    }
    const textHeader = path.join(flight, 'native/include/openfl_desktop_text.h');
    if (existsSync(textHeader)) {
      args.push('-D', 'openfl_flight_desktop_text');
      const textApi = readFileSync(textHeader, 'utf8');
      if (textApi.includes('openfl_desktop_clipboard_watch('))
        args.push('-D', 'openfl_flight_desktop_clipboard_watch');
      if (textApi.includes('openfl_desktop_clipboard_set_items('))
        args.push('-D', 'openfl_flight_desktop_clipboard_formats');
    }
    const textCanvasHeader = path.join(flight, 'native/include/openfl_desktop_text_canvas.h');
    if (existsSync(textCanvasHeader)) {
      args.push('-D', 'openfl_flight_desktop_text_canvas');
      const textCanvasApi = readFileSync(textCanvasHeader, 'utf8');
      if (textCanvasApi.includes('openfl_desktop_text_canvas_rasterize('))
        args.push('-D', 'openfl_flight_desktop_text_raster');
      if (textCanvasApi.includes('openfl_desktop_text_canvas_rasterize_monochrome('))
        args.push('-D', 'openfl_flight_desktop_text_raster_monochrome');
    }
    const windowHeader = path.join(flight, 'native/include/openfl_desktop_window.h');
    if (existsSync(windowHeader)) {
      args.push('-D', 'openfl_flight_desktop_window');
      const windowApi = readFileSync(windowHeader, 'utf8');
      if (windowApi.includes('openfl_desktop_window_screens('))
        args.push('-D', 'openfl_flight_desktop_screens');
      if (windowApi.includes('openfl_desktop_window_text_input_area('))
        args.push('-D', 'openfl_flight_desktop_window_controls');
      if (windowApi.includes('openfl_desktop_window_set_icon('))
        args.push('-D', 'openfl_flight_desktop_window_icon');
      if (windowApi.includes('openfl_desktop_window_set_mouse_lock('))
        args.push('-D', 'openfl_flight_desktop_window_mouse_lock');
      if (windowApi.includes('openfl_desktop_window_take_drop('))
        args.push('-D', 'openfl_flight_desktop_window_drops');
      else if (windowApi.includes('openfl_desktop_window_take_drop_file('))
        args.push('-D', 'openfl_flight_desktop_window_drop_files');
      if (windowApi.includes('openfl_desktop_window_take_notification('))
        args.push('-D', 'openfl_flight_desktop_window_notifications');
      if (windowApi.includes('openfl_desktop_window_read_presentation_pixels('))
        args.push('-D', 'openfl_flight_desktop_window_capture');
      if (windowApi.includes('openfl_desktop_window_poll_context_loss('))
        args.push('-D', 'openfl_flight_desktop_context_loss');
    }
    const tileHeader = path.join(flight, 'native/include/openfl_desktop_tiles.h');
    if (existsSync(tileHeader)) {
      args.push('-D', 'openfl_flight_desktop_tiles');
      const tileApi = readFileSync(tileHeader, 'utf8');
      if (tileApi.includes('openfl_desktop_graphics_begin_frame('))
        args.push('-D', 'openfl_flight_desktop_graphics_frame');
      if (tileApi.includes('openfl_desktop_graphics_render_paths('))
        args.push('-D', 'openfl_flight_desktop_graphics_render_paths');
    }
    const displayHeader = path.join(flight, 'native/include/openfl_desktop_display.h');
    if (existsSync(displayHeader)) {
      args.push('-D', 'openfl_flight_desktop_display_modes');
      const displayApi = readFileSync(displayHeader, 'utf8');
      if (displayApi.includes('openfl_desktop_display_watch_orientation('))
        args.push('-D', 'openfl_flight_desktop_display_orientation');
      if (displayApi.includes('openfl_desktop_display_get_screen_timeout('))
        args.push('-D', 'openfl_flight_desktop_screen_timeout');
    }
    const graphicsHeader = path.join(flight, 'native/include/openfl_desktop_graphics.h');
    if (existsSync(graphicsHeader)) {
      args.push('-D', 'openfl_flight_desktop_graphics');
      if (readFileSync(graphicsHeader, 'utf8').includes('openfl_desktop_graphics_rasterize('))
        args.push('-D', 'openfl_flight_desktop_graphics_raster');
      if (readFileSync(graphicsHeader, 'utf8').includes('openfl_desktop_graphics_explain_scale9('))
        args.push('-D', 'openfl_flight_desktop_scale9_explain');
    }
    // HashLink's fmt library beside an application that binds it (flighthost.HashLinkFormat)
    if (target === 'hl') args.push('--macro', 'flighthost.HashLinkFormat.configure()');
    args.push(...(target === 'hl' ? ['-hl', path.join(output, 'app.hl')] : ['-cpp', output]));
    const env = {
      ...process.env,
      HAXEFLIXEL_LINK_NATIVE_RUNTIME: process.env.HAXEFLIXEL_LINK_NATIVE_RUNTIME ?? path.join(root, 'scripts/stage-flight-runtime-file.mjs'),
    };
    run(process.env.HAXE_COMMAND ?? 'haxe', args, projectHxml ? process.cwd() : compilerDirectory, env);
  }
  if (assetsPath) cpSync(path.resolve(assetsPath), path.join(output, 'assets'), { recursive: true });
} finally {
  rmSync(compilerDirectory, { recursive: true, force: true });
}

function run(command, arguments_, cwd, env = process.env) {
  const result = spawnSync(command, arguments_, { cwd, env, stdio: 'inherit' });
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error(`${command} failed (${result.status ?? result.signal})`);
}
