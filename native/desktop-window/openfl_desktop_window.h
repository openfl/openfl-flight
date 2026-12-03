#ifndef OPENFL_DESKTOP_WINDOW_H
#define OPENFL_DESKTOP_WINDOW_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct DesktopWindowGeometry DesktopWindowGeometry;

bool openfl_desktop_open_url(const uint8_t *url, uint32_t length);
DesktopWindowGeometry *openfl_desktop_window_geometry(const void *window, bool winit);
/* destination must have space for four little-endian 32-bit integers. */
bool openfl_desktop_window_read(const DesktopWindowGeometry *geometry, uint8_t *destination);
bool openfl_desktop_window_resize(const DesktopWindowGeometry *geometry, int32_t width, int32_t height);
bool openfl_desktop_window_active(const DesktopWindowGeometry *geometry);
bool openfl_desktop_window_fullscreen(const DesktopWindowGeometry *geometry);
bool openfl_desktop_window_title(const DesktopWindowGeometry *geometry, const uint8_t *title, uint32_t length);
bool openfl_desktop_window_command(const DesktopWindowGeometry *geometry, uint32_t command, int32_t first, int32_t second);
void openfl_desktop_window_geometry_free(DesktopWindowGeometry *geometry);

#ifdef __cplusplus
}
#endif

#endif
