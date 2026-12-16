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
| desktop-display | Screen timeout | `flight_set_sdl_host_display_keep_awake`, `flight_set_winit_host_display_keep_awake`, `flight_acquire_power_keep_awake`, `flight_release_power_keep_awake` | SDL turns the screen saver off at video start (kept `sdl-allow-screensaver` patch) |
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

Pending builder's list: filters, Stage3D (GL C and WGPU), tiles, bitmap, graphics, shape rasterizer, scene, text, text canvas, audio samples, WGPU display and filter.
