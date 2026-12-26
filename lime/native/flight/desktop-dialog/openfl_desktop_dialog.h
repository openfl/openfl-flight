#ifndef OPENFL_DESKTOP_DIALOG_H
#define OPENFL_DESKTOP_DIALOG_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct OpenflDesktopDialog OpenflDesktopDialog;

OpenflDesktopDialog *openfl_open_desktop_dialog(const void *host, int32_t operation, bool multiple, const uint8_t *options, int32_t length);
/* Returns zero while pending, otherwise the required output buffer size. */
int32_t openfl_poll_desktop_dialog(OpenflDesktopDialog *dialog, uint8_t *output, int32_t capacity);
void openfl_close_desktop_dialog(OpenflDesktopDialog *dialog);

#ifdef __cplusplus
}
#endif

#endif
