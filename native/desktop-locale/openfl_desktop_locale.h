#ifndef OPENFL_DESKTOP_LOCALE_H
#define OPENFL_DESKTOP_LOCALE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Returns the required byte count for the first preferred SDL locale. */
int32_t openfl_read_desktop_locale(uint8_t *output, int32_t capacity);
int32_t openfl_read_desktop_user_folder(int32_t folder, uint8_t *output, int32_t capacity);

#ifdef __cplusplus
}
#endif

#endif
