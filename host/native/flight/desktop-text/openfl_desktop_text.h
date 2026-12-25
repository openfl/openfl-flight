#ifndef OPENFL_DESKTOP_TEXT_H
#define OPENFL_DESKTOP_TEXT_H

#include "flight_ffi.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef struct FlightTextHost FlightTextHost;
typedef struct FlightSdlServiceHost FlightSdlServiceHost;

FlightNode *openfl_desktop_text_create(FlightTextHost *host);
bool openfl_desktop_text_formats(const FlightNode *node, const uint8_t *bytes, int32_t length);
bool openfl_desktop_text_options(const FlightNode *node, const uint8_t *bytes, int32_t length);
void openfl_desktop_text_focus(const FlightNode *node, bool focused);
bool openfl_desktop_text_key(const FlightNode *node, const uint8_t *bytes, int32_t length);
void *openfl_desktop_text_layout(const FlightNode *node);
double openfl_desktop_text_line_height(const void *layout, int32_t index);
bool openfl_desktop_text_set_string(const FlightNode *node, const uint8_t *bytes, int32_t length);
void openfl_desktop_text_insert(const FlightNode *node, const uint8_t *bytes, int32_t length);
int32_t openfl_desktop_text_string(const FlightNode *node, uint8_t *bytes, int32_t capacity);
int32_t openfl_desktop_text_restrict(const FlightNode *node, const uint8_t *input, int32_t length, int32_t replacing, uint8_t *output, int32_t capacity);
double openfl_desktop_text_scroll(const FlightNode *node, bool vertical);
int32_t openfl_desktop_text_read_clipboard(FlightSdlServiceHost *host, uint8_t *bytes, int32_t capacity);
bool openfl_desktop_text_write_clipboard(FlightSdlServiceHost *host, const uint8_t *bytes, int32_t length);
typedef struct DesktopClipboardWatch DesktopClipboardWatch;
DesktopClipboardWatch *openfl_desktop_clipboard_watch(FlightSdlServiceHost *host);
bool openfl_desktop_clipboard_watch_take(const DesktopClipboardWatch *watch);
void openfl_desktop_clipboard_watch_free(DesktopClipboardWatch *watch);
bool openfl_desktop_clipboard_set_items(const uint8_t *data, int32_t length);
int32_t openfl_desktop_clipboard_get_data(const uint8_t *mime_type, int32_t mime_length, uint8_t *destination, int32_t capacity);
bool openfl_desktop_clipboard_has_data(const uint8_t *mime_type, int32_t mime_length);

#ifdef __cplusplus
}
#endif

#endif
