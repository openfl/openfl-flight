#ifndef OPENFL_DESKTOP_DISPLAY_H
#define OPENFL_DESKTOP_DISPLAY_H

#include "openfl_desktop_window.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef struct DisplayOrientationEvents DisplayOrientationEvents;
DisplayOrientationEvents *openfl_desktop_display_watch_orientation(void);
/* Writes the Lime display index, the orientation and Lime's display event type (0 orientation, 2 connected,
   3 disconnected, 4 moved) as three little-endian 32-bit integers. */
bool openfl_desktop_display_take_orientation(const DisplayOrientationEvents *pending, uint8_t *destination);
bool openfl_desktop_display_push_event(int32_t kind, int32_t display, int32_t data);
/* As openfl_desktop_display_push_event, naming the display by its SDL ID. */
bool openfl_desktop_display_push_sdl_event(int32_t kind, uint32_t display, int32_t data);
void openfl_desktop_display_unwatch_orientation(DisplayOrientationEvents *pending);

typedef struct FlightSdlServiceHost FlightSdlServiceHost;
/* Screen timeout through the service host's display keep-awake hold. A null host reports it allowed. */
bool openfl_desktop_display_get_screen_timeout(FlightSdlServiceHost *host);
bool openfl_desktop_display_set_screen_timeout(FlightSdlServiceHost *host, bool allowed);

int32_t openfl_desktop_display_count(const DesktopWindowGeometry *geometry);
/* A null window queries system displays. Index -1 selects the given window's display. */
int32_t openfl_desktop_display_read(const DesktopWindowGeometry *geometry, int32_t index, uint8_t *destination, int32_t capacity);
/* Writes four little-endian 32-bit integers for the dimensions, refresh rate and pixel format. */
bool openfl_desktop_display_mode(const DesktopWindowGeometry *geometry, uint8_t *destination);
bool openfl_desktop_display_set_mode(const DesktopWindowGeometry *geometry, int32_t width, int32_t height, int32_t refresh_rate, int32_t pixel_format);

#ifdef __cplusplus
}
#endif

#endif
