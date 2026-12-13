import { spawnSync } from 'node:child_process';
import { cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { flightPackageVersion } from './flight-source-patches.mjs';
import { prepareFlightRuntimeMacro } from './stage-flight-runtime-file.mjs';

const [target, packagePath, sourcePath, main, outputPath, assetsPath, projectHxml] = process.argv.slice(2);
if (!['web', 'hl', 'cpp'].includes(target) || !packagePath || !sourcePath || !main || !outputPath) {
  throw new Error('Usage: node scripts/build-flight-app.mjs <web|hl|cpp> <extracted Flight package> <source dir> <Main> <output dir> [assets dir] [project HXML]');
}
const root = path.resolve(import.meta.dirname, '..');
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
  '-cp', path.join(root, 'src'), '-cp', path.join(root, 'shared/src'), '-cp', path.resolve(sourcePath), '-cp', path.join(flight, 'lib'),
  '--macro', 'flight_hx.Package.configure()', '-D', `flight=${flightPackageVersion}`, '-D', 'openfl=9.5.2',
  '-main', main, '-dce', 'full',
];
mkdirSync(output, { recursive: true });
const compilerDirectory = mkdtempSync(path.join(os.tmpdir(), 'openfl-app-'));
try {
  if (target === 'web') {
    const entry = path.join(compilerDirectory, 'entry.mjs');
    if (projectHxml) args.push('-cp', path.join(flight, 'tools/esm'));
    args.push('-D', 'html5', '-D', 'flight_esm', '-D', 'js-enums-as-arrays',
      '--macro', 'openfl.utils._internal.ExtraParamsMacro.configureFlightWeb()',
      '--macro', 'openfl._internal.FlightEsmGenerator.configure()', '-js', entry);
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
    if (provenance.source.patches.some(patch => patch.path === 'patches/flight/openfl-text-font-vertical-metrics.patch'))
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
    if (existsSync(bitmapHeader) && readFileSync(bitmapHeader, 'utf8').includes('openfl_desktop_bitmap_version('))
      args.push('-D', 'openfl_flight_desktop_bitmap_version');
    if (existsSync(path.join(flight, 'native/include/openfl_desktop_dialog.h')))
      args.push('-D', 'openfl_flight_desktop_dialog');
    if (existsSync(path.join(flight, 'native/include/openfl_desktop_filters.h')))
      args.push('-D', 'openfl_flight_desktop_filters');
    const compressionHeader = path.join(flight, 'native/include/openfl_compression.h');
    if (existsSync(compressionHeader)) {
      args.push('-D', 'openfl_flight_desktop_compression');
      if (readFileSync(compressionHeader, 'utf8').includes('openfl_compression_decode_lime_zlib('))
        args.push('-D', 'openfl_flight_desktop_lime_zlib');
    }
    const flightHeader = path.join(flight, 'native/include/flight_ffi.h');
    if (process.platform !== 'win32' && existsSync(flightHeader) &&
        readFileSync(flightHeader, 'utf8').includes('flight_try_spawn_native_shell_process('))
      args.push('-D', 'openfl_flight_desktop_process');
    if (existsSync(path.join(flight, 'native/include/openfl_desktop_input.h')))
      args.push('-D', 'openfl_flight_desktop_input');
    const videoHeader = path.join(flight, 'native/include/openfl_desktop_video.h');
    if (existsSync(videoHeader)) {
      args.push('-D', 'openfl_flight_desktop_video');
      if (readFileSync(videoHeader, 'utf8').includes('openfl_desktop_video_playback_info('))
        args.push('-D', 'openfl_flight_desktop_video_info');
    }
    const stage3dWgpuHeader = path.join(flight, 'native/include/openfl_desktop_stage3d_wgpu.h');
    if (existsSync(stage3dWgpuHeader)) {
      args.push('-D', 'openfl_flight_desktop_stage3d_wgpu');
      const stage3dWgpuApi = readFileSync(stage3dWgpuHeader, 'utf8');
      if (stage3dWgpuApi.includes('openfl_desktop_stage3d_wgpu_layer_composite('))
        args.push('-D', 'openfl_flight_desktop_stage3d_wgpu_composition');
      if (stage3dWgpuApi.includes('openfl_desktop_stage3d_wgpu_layer_read_region('))
        args.push('-D', 'openfl_flight_desktop_stage3d_wgpu_target');
      if (stage3dWgpuApi.includes('openfl_desktop_stage3d_wgpu_program_create('))
        args.push('-D', 'openfl_flight_desktop_stage3d_wgpu_program');
      if (stage3dWgpuApi.includes('openfl_desktop_stage3d_wgpu_buffer_create('))
        args.push('-D', 'openfl_flight_desktop_stage3d_wgpu_buffers');
      if (stage3dWgpuApi.includes('openfl_desktop_stage3d_wgpu_draw_submit('))
        args.push('-D', 'openfl_flight_desktop_stage3d_wgpu_draw');
    }
    const gamepadHeader = path.join(flight, 'native/include/openfl_desktop_gamepad.h');
    if (existsSync(gamepadHeader)) {
      args.push('-D', 'openfl_flight_desktop_gamepad');
      const gamepadApi = readFileSync(gamepadHeader, 'utf8');
      if (gamepadApi.includes('openfl_read_desktop_joystick('))
        args.push('-D', 'openfl_flight_desktop_joystick');
      if (gamepadApi.includes('openfl_attach_desktop_gamepad(FlightSdlServiceHost'))
        args.push('-D', 'openfl_flight_desktop_gamepad_service');
    }
    if (existsSync(path.join(flight, 'native/include/openfl_desktop_keyboard.h')))
      args.push('-D', 'openfl_flight_desktop_keyboard');
    const localeHeader = path.join(flight, 'native/include/openfl_desktop_locale.h');
    if (existsSync(localeHeader)) {
      args.push('-D', 'openfl_flight_desktop_locale');
      if (readFileSync(localeHeader, 'utf8').includes('openfl_read_desktop_user_folder('))
        args.push('-D', 'openfl_flight_desktop_user_folders');
    }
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
      if (readFileSync(textHeader, 'utf8').includes('openfl_desktop_clipboard_watch('))
        args.push('-D', 'openfl_flight_desktop_clipboard_watch');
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
      if (windowApi.includes('openfl_desktop_window_take_drop_file('))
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
    }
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
