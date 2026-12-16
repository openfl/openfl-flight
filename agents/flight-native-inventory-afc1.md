# Native code compiled beside Flight at afc19e5d

Requested by the user on 2026-12-16. This lists the native Rust and C that this repo still compiles beside Flight, with the Flight C function that would replace each piece today, or "none". The list is what stands between this repo and shipping no binary of its own. C names come from the generated surface at flight-hx da77c07e and the `extern "C"` functions in `crates/flight-ffi`.

## Host side (review)

| Piece | What it does | Flight C replacement | Missing in Flight |
|---|---|---|---|
| desktop-window | Shared native loops, SDL/Winit host creation and pump, stencil request | `flight_create_sdl_native_event_loop`, `flight_create_sdl_host_on_native_event_loop`, `flight_create_winit_native_event_loop`, `flight_create_winit_native_window`, `flight_pump_native_event_loop`, `flight_pump_winit_host`, `flight_set_sdl_host_options_stencil` | No C call pumps one Winit window on a shared loop without its siblings; Winit's one-loop-per-process lifetime is handled here |
| desktop-window | Geometry, focus, fullscreen, min/max/restore, size limits | `flight_set_window_size`, `flight_set_window_position`, `flight_set_window_frame`, `flight_get_window_bounds`, `flight_focus_window`, `flight_minimize_window`, `flight_maximize_window`, `flight_restore_window`, `flight_set_window_minimum_size`, `flight_set_window_maximum_size`, `flight_get_window_focus_state`, `flight_get_window_fullscreen_state`, `flight_set_window_fullscreen` | Nothing |
| desktop-window | Title, icon | `flight_set_window_title`, `flight_set_window_icon_pixels` | Nothing |
| desktop-window | Opacity | `flight_set_window_opacity` exists | Neither desktop host implements it (`set_opacity: None`) |
| desktop-window | Cursor shape, hide/show | `flight_set_sdl_host_cursor`, `flight_set_winit_host_cursor` | Nothing |
| desktop-window | Mouse lock | `flight_get_sdl_host_input_pointer_lock_capability`, `flight_get_winit_host_input_pointer_lock_capability`, `flight_exit_app_input_pointer_lock` | No C call to request a lock (Rust capability only); keeping the lock across focus loss is done here |
| desktop-window | Mouse warp | `flight_set_input_cursor_position` | Nothing |
| desktop-window | IME text input area | `flight_set_input_text_candidate_rectangle` | Nothing |
| desktop-window | Message box | `flight_show_message_dialog` with `flight_get_sdl_service_host_message_dialog` | Winit has no message-dialog capability; needs an SDL service host |
| desktop-window | Open URL | `flight_open_shell_external_url` | Nothing |
| desktop-window | Close requests, file drops | `flight_connect_app_window_on_close_request`, `flight_attach_window_close`, `flight_attach_window_drop_file` | Holding the native close until OpenFL listeners have seen it is done here |
| desktop-window | Expose, visibility, placement notices | `flight_attach_window_expose`, `flight_attach_window_visibility`, `flight_attach_window_focus` | X11 hide/show/minimize/restore notices (the kept `winit-x11-notices` patch) |
| desktop-window | Presentation readback | `flight_enable_winit_host_presented_frame_capture`, `flight_read_winit_host_presented_frame`, `flight_read_sdl_host_gl_pixels` | Nothing |
| desktop-window | Context loss watch and restore | `flight_connect_app_window_on_render_context_lost`, `flight_restore_sdl_host_gl_context`, `flight_explain_sdl_host_gl_reset_detection` | Forcing a loss for tests: none |
| desktop-window | Finding the `SDL_Window*` | none | Flight keeps the SDL window private; every raw SDL call in the window and display overlays exists because of this |
| desktop-display | Screens | `flight_get_screens`, `flight_get_primary_screen`, `flight_get_screen_by_id`, `flight_get_screen_info_*` | Lime's display index; physical-mm DPI comes from an X11 dlopen |
| desktop-display | Display modes | `flight_get_screen_display_modes`, `flight_get_screen_current_mode`, `flight_set_window_exclusive_fullscreen` | Winit screens leave the refresh rate unset; no closest-mode match |
| desktop-display | Screen timeout | `flight_set_sdl_host_display_keep_awake`, `flight_set_winit_host_display_keep_awake`, `flight_acquire_power_keep_awake`, `flight_release_power_keep_awake` | SDL turns the screen saver off at video start; the kept `sdl-allow-screensaver` patch re-enables it after video starts |
| desktop-input | Pointer, relative, wheel ingress | `flight_attach_pointer_input`, `flight_attach_relative_pointer_input`, `flight_attach_wheel_input` | Nothing for the base stream |
| desktop-input | SDL first-finger mouse; Winit locked-pointer clamp | none | No first-finger mouse synthesis in SDL order; no emulated lock where Winit can only confine |
| desktop-gamepad | Connections, identity, counts, rumble | `flight_get_sdl_service_host_gamepad_*`, `flight_set_sdl_service_host_gamepad_raw_mapped`, `flight_play_input_gamepad_rumble` | Mapped controls in SDL order with analog triggers and raw hats; raw events last one pump, so an SDL event watch stays here |
| desktop-gamepad | Runtime mappings, GUID string | none | Mappings only at backend creation (Rust); no GUID string |
| desktop-keyboard | Key and text records | `flight_attach_keyboard_input`, `flight_attach_text_input`, `flight_get_input_keyboard_data_*` | Nothing |
| desktop-locale | Preferred locale | `flight_get_app_locale`, `flight_get_app_system_locale` | Only the first preferred locale |
| desktop-locale | User folders | `flight_get_app_directory_path` exists | No desktop host fills `HostAppPathCapability` |
| desktop-dialog | Open, save, directory dialogs | `flight_show_open_file_dialog`, `flight_show_save_file_dialog`, `flight_show_open_directory_dialog` | No title or starting location |
| desktop-video | Video surface and playback | `flight_create_wgpu_video_host`, `flight_create_gl_video_host`, `flight_load_video_resource_from_url`, `flight_create_video_texture` | Glue only (pause and seek state) |
| desktop-audio | Device open/suspend, play with pan | `flight_get_sdl_service_host_audio_device`, `flight_suspend_audio_device`, `flight_resume_audio_device`, `flight_play_audio_resource`, `flight_set_audio_channel_pan` | Per-device sample-rate bookkeeping (glue) |
| compression | Raw deflate, zlib member, Lime zlib errors | `flight_decompress_deflate_member`, `flight_decode_deflate_member` | Lime's partial-chunk discard is done here |
| audio, bitmap (C shims) | Decode to PCM16, image decode | Already pure Flight C | HashLink adapters only |
| vorbis | Lime `VorbisFile` (bundled libogg/libvorbis) | none | No streaming Vorbis API (seek, reads, comments) |
| cairo | Lime `Cairo`, FreeType metrics, HarfBuzz shaping (dlopen) | partly `flight_get_glyph_outline_with_text_host`, `flight_get_glyph_index_for_code_point_with_text_host` | No immediate-mode 2D context in C; no shaped-buffer output |
| shared/process | Spawn, stdio, wait, kill | `flight_spawn_native_shell_process` and siblings | Stdin write is not SIGPIPE-safe; masked here |
| shared/curl | Lime `CURL` easy/multi (dlopen libcurl) | none (`flight_send_net_request` is HTTP only) | No libcurl-compatible options, info or multi |
| shared/local-connection | Named `LocalConnection` endpoints | partly `flight_create_unix_ipc_host`, `flight_send_unix_ipc_message_to`, `flight_poll_unix_ipc_message` | Unix only; exclusive name ownership |

## Render side (builder)

C names were checked against the desktop SDK header built from this tree (afc19e5d with both slices).

| Piece | What it does | Flight C replacement | Missing in Flight |
|---|---|---|---|
| desktop-filters | Flash filter chains on cached and grouped content (GL and WGPU): blur, glow, shadow, bevel, convolution, displacement, color matrix, shader filters, knockout and inner modes, quality passes | `flight_get_gl_*_effect_runner` and `flight_get_wgpu_*_effect_runner` (blur, bevel, convolution, displacement, composite, blend), `flight_apply_convolution_effect_large_kernel_to_wgpu`, `flight_create_render_cache` | Flash's blur kernel and quality passes, knockout/hideObject composition and the Flash color rounding; the filter chain over a cached group is ours |
| desktop-filters | Blend-mode groups and backdrop blends (DARKEN, DIFFERENCE, HARDLIGHT, INVERT, LIGHTEN, OVERLAY, ALPHA, ERASE, LAYER) on GL and WGPU | `flight_create_blend_effect`, `flight_get_gl_blend_effect_runner`, `flight_register_gl_blend_effect_backdrop`, `flight_register_wgpu_blend_effect_backdrop` | Grouping a container as one layer and copying the backdrop under it; INVERT; Winit backdrop copies need presented-frame capture on |
| desktop-filters | cacheAsBitmap masks and cached-alpha masks | `flight_create_render_cache` | Masking a cached object by a cached mask's alpha |
| desktop-wgpu-filter | WGPU pass for OpenFL ShaderFilter programs | `flight_create_wgpu_custom_shader_effect_bindings`, `flight_create_custom_shader_effect` | Running Flash/OpenFL shader sources (GLSL with OpenFL uniforms) |
| desktop-wgpu-display | WGPU pipelines for Graphics shader fills and tile shaders | `flight_begin_wgpu_custom_draw`, `flight_end_wgpu_custom_draw`, `flight_get_wgpu_custom_draw_target_width` and siblings | OpenFL GraphicsShader parameter and texture binding model |
| desktop-tiles | Tilemap, drawQuads, drawTriangles and tile shaders/color transforms on GL and WGPU; draw-path tracking for tests; capture; reuse of unchanged WGPU bitmap uploads | `flight_append_quad_batch_instance` and the quad-batch family | Per-tile color transform and shader; per-instance alpha with Flash rounding; byte-compare upload reuse (Flight declined it) |
| desktop-graphics | Flash Graphics commands, scale9 grid mapping of fills, strokes, gradients and bitmap fills, mask clips, raster requests | `flight_map_scale9_shape_commands`, `flight_map_scale9_shape_draw_triangles`, `flight_create_shape_scale9_mapper`, `flight_register_shape_bounds_command` | Flash scale9 paint mapping (gradient and bitmap matrices, nonrepeating edge extension) |
| desktop-shape-rasterizer | tiny-skia rasterizer with Cairo-equivalent coverage for OpenFL Graphics (incl. drawTriangles, bitmap strokes) on GL and WGPU | `flight_register_gl_shape_rasterizer`, `flight_register_wgpu_shape_rasterizer` | Coverage that matches the Cairo reference; OpenFL's triangle and bitmap-stroke commands |
| desktop-bitmap | BitmapData copyPixels/merge/threshold/palette/noise with Flash rounding, draw sampling, encode, version reads | `flight_copy_bitmap_pixels`, `flight_copy_bitmap_channel`, `flight_merge_bitmap`, `flight_apply_bitmap_threshold`, `flight_apply_bitmap_palette_map`, `flight_fill_bitmap_noise`, `flight_fill_bitmap_perlin_noise`, `flight_encode_image` | Flash's straight/premultiplied round trips and composite rounding; overlapping region transfer |
| desktop-text | Native TextField: rich text node, formats from OpenFL, keyboard editing, UTF-16 layout queries, clipboard watch | `flight_create_rich_text`, `flight_set_rich_text_*`, `flight_handle_text_input_keyboard`, `flight_compute_rich_text_line_metrics`, `flight_attach_clipboard_watch` | Hinted whole-pixel advances with tracking; UTF-16 index queries over scalar layouts |
| desktop-text-canvas | tiny-skia Canvas 2D provider for text and the shape rasterizer (GL and WGPU image sources); TextField raster for BitmapData.draw | `flight_create_native_canvas_host_with_text_host`, `flight_get_native_canvas_host_capability`, `flight_read_native_canvas_surface_pixels` (only with the `host-canvas` feature, which the desktop SDK does not build) | OpenFL monochrome glyph placement; a pixmap shared with the shape rasterizer. Patch keeps `draw_rich_text_to_canvas` and `layout_rich_text` public |
| desktop-audio-samples | OpenAL-style sample streams, direct filter, EFX echo slots and filtered sends | `flight_create_audio_stream`, `flight_set_audio_stream_send` and the bus functions cover the media layer; the source-level stream, send and processor-registry capabilities this overlay uses are Rust only | The EFX echo and send filter are OpenFL processors registered on Flight's mixer; no C registration of an effect processor |
| desktop-stage3d-wgpu | Stage3D on WGPU: programs from AGAL/GLSL, buffers, textures incl. BC, layers, depth/stencil state, batched draws, composition into the frame | `flight_begin_wgpu_custom_draw` and `flight_end_wgpu_custom_draw` for drawing into a C render pass | The Stage3D state model, AGAL translation and texture formats |
| stage3d (C) | Stage3D on GL: command buffer executor | none | Same as above, for GL |
| desktop-scene | Node handles and scene glue shared by the overlays | none | Glue |

