#ifndef OPENFL_DESKTOP_WINDOW_H
#define OPENFL_DESKTOP_WINDOW_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct DesktopWindowGeometry DesktopWindowGeometry;

/* Windows share one native event loop per backend. Destroy SDL hosts with openfl_desktop_destroy_sdl_host
   and Winit hosts with flight_destroy_winit_host. */
void *openfl_desktop_create_sdl_host(const void *options);
void openfl_desktop_destroy_sdl_host(void *host);
void *openfl_desktop_create_winit_host(const char *title, uint32_t width, uint32_t height, bool visible, bool transparent, uint32_t power_preference);
void *openfl_desktop_create_winit_host_without_surface(const char *title, uint32_t width, uint32_t height, bool visible, bool transparent, uint32_t power_preference);
uint32_t openfl_desktop_pump_winit_host(void *host);

bool openfl_desktop_open_url(const uint8_t *url, uint32_t length);
void openfl_desktop_window_request_sdl_stencil(void *options);
void openfl_desktop_window_request_sdl_without_renderer(void *options);
void openfl_desktop_window_request_sdl_antialias(void *options, bool antialias);
/* Waits up to timeout_ms for SDL's next event, leaving it queued, or for openfl_desktop_wake_events; true if one came */
bool openfl_desktop_wait_events(int32_t timeout_ms);
/* Waits up to timeout_ms for the Winit host's next event, leaving it queued, or for openfl_desktop_wake_events */
bool openfl_desktop_wait_winit_host(void *host, int32_t timeout_ms);
/* Ends a wait of openfl_desktop_wait_events or openfl_desktop_wait_winit_host early, from any thread */
void openfl_desktop_wake_events(void);
void openfl_desktop_window_request_sdl_transparent(void *options);
DesktopWindowGeometry *openfl_desktop_window_geometry(const void *window, bool winit);
void openfl_desktop_window_watch_wgpu_loss(const DesktopWindowGeometry *geometry, const void *state);
bool openfl_desktop_window_poll_context_loss(const DesktopWindowGeometry *geometry);
bool openfl_desktop_window_restore_gl(const DesktopWindowGeometry *geometry);
bool openfl_desktop_window_force_context_loss(const DesktopWindowGeometry *geometry);
/* Removes the next window notification and returns zero when the queue is empty. */
int32_t openfl_desktop_window_take_notification(const DesktopWindowGeometry *geometry);
/* Reads and removes one UTF-8 path if capacity is sufficient. Returns its byte count. */
int32_t openfl_desktop_window_take_drop(const DesktopWindowGeometry *geometry, uint8_t *destination, int32_t capacity);
/* destination must have space for four little-endian 32-bit integers. */
bool openfl_desktop_window_read(const DesktopWindowGeometry *geometry, uint8_t *destination);
/* Returns the count. Writes eight little-endian int32 fields per screen when capacity covers the count. */
int32_t openfl_desktop_window_screens(const DesktopWindowGeometry *geometry, uint8_t *destination, int32_t capacity);
bool openfl_desktop_window_resize(const DesktopWindowGeometry *geometry, int32_t width, int32_t height);
bool openfl_desktop_window_active(const DesktopWindowGeometry *geometry);
bool openfl_desktop_window_fullscreen(const DesktopWindowGeometry *geometry);
void openfl_desktop_window_text_input_rect(const DesktopWindowGeometry *geometry, int32_t x, int32_t y, int32_t width, int32_t height);
bool openfl_desktop_window_title(const DesktopWindowGeometry *geometry, const uint8_t *title, uint32_t length);
/* Capture the most recently presented Winit frame as premultiplied RGBA bytes. */
bool openfl_desktop_window_enable_presentation_capture(const DesktopWindowGeometry *geometry);
bool openfl_desktop_window_enable_screen_copy(const DesktopWindowGeometry *geometry);
bool openfl_desktop_window_presentation_size(const DesktopWindowGeometry *geometry, uint8_t *output);
bool openfl_desktop_window_native_handles(const DesktopWindowGeometry *geometry, uint8_t *output);
bool openfl_desktop_window_read_presentation_pixels(const DesktopWindowGeometry *geometry, int32_t x, int32_t y,
    int32_t width, int32_t height, uint8_t *output, int32_t length);
/* Loads width * height straight RGBA octets, four per pixel. */
bool openfl_desktop_window_set_icon(const DesktopWindowGeometry *geometry, const uint8_t *pixels, int32_t length, int32_t width, int32_t height);
bool openfl_desktop_window_present_pixels(const DesktopWindowGeometry *geometry, const uint8_t *pixels, int32_t length, int32_t width, int32_t height);
bool openfl_desktop_window_mouse_lock(const DesktopWindowGeometry *geometry);
bool openfl_desktop_window_set_mouse_lock(const DesktopWindowGeometry *geometry, bool enabled);
bool openfl_desktop_window_text_input_area(const DesktopWindowGeometry *geometry, int32_t x, int32_t y, int32_t width, int32_t height);
bool openfl_desktop_window_alert(const DesktopWindowGeometry *geometry, const uint8_t *text, int32_t length);
bool openfl_desktop_window_command(const DesktopWindowGeometry *geometry, uint32_t command, int32_t first, int32_t second);
/* Puts the window just above or below other, or at the back with no other, without activating it. */
bool openfl_desktop_window_order(const DesktopWindowGeometry *geometry, const DesktopWindowGeometry *other, bool above);
/* Hands moving (edges 0) or resizing from edges (1 top, 2 bottom, 4 left, 8 right) to the window manager. */
bool openfl_desktop_window_move_resize(const DesktopWindowGeometry *geometry, int32_t edges);
/* Confines the pointer to the rectangle, or frees it with a width or height of 0 or less. */
bool openfl_desktop_window_mouse_rect(const DesktopWindowGeometry *geometry, int32_t x, int32_t y, int32_t width, int32_t height);
bool openfl_desktop_window_push_event(const DesktopWindowGeometry *geometry, int event_type, int start, int length, const unsigned char *text, int text_length);
bool openfl_desktop_window_custom_cursor(const DesktopWindowGeometry *geometry, const unsigned char *pixels, int width, int height, int stride, int hot_x, int hot_y);
bool openfl_desktop_window_minimize_on_focus_loss(const DesktopWindowGeometry *geometry, int value);
bool openfl_desktop_window_keyboard_grab(const DesktopWindowGeometry *geometry, bool grab);
/* Asks for light (1) or dark (2) decorations, or the system's own (0). */
bool openfl_desktop_window_set_appearance(const DesktopWindowGeometry *geometry, int32_t appearance);
bool openfl_desktop_window_set_bypass_compositor(const DesktopWindowGeometry *geometry, int32_t bypass);
/* Writes one value into out and returns how many doubles it wrote, or -1: 0 the native handle, its display and
   its kind; 1 the system theme (0 unknown, 1 light, 2 dark); 2 the window's display scale. out holds 3 or more. */
int32_t openfl_desktop_window_query(const DesktopWindowGeometry *geometry, uint32_t query, unsigned char *out, int32_t capacity);
void openfl_desktop_window_geometry_free(DesktopWindowGeometry *geometry);

#ifdef __cplusplus
}
#endif

#endif
