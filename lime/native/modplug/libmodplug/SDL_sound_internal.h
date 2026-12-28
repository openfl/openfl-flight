/*
 * lime-flight: stands in for SDL_sound's internal header, which libmodplug (as SDL_sound 2 carries it, at the commit
 * Lime 8.4.0 pins, 502409fb) includes for SDL's types and C library wrappers. Each is the C library's own function, as
 * SDL's are where it has a C library, so the module renders as it does in Lime; the random numbers libmodplug's
 * volume and pan swing take are SDL_sound's generator (__Sound_rand in SDL_sound.c).
 */
#ifndef LIME_FLIGHT_MODPLUG_SDL_SHIM_H
#define LIME_FLIGHT_MODPLUG_SDL_SHIM_H

#include <stdint.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
#include <math.h>

typedef int8_t Sint8;
typedef uint8_t Uint8;
typedef int16_t Sint16;
typedef uint16_t Uint16;
typedef int32_t Sint32;
typedef uint32_t Uint32;
typedef int64_t Sint64;
typedef uint64_t Uint64;

#define SDL_malloc malloc
#define SDL_calloc calloc
#define SDL_free free
#define SDL_memcpy memcpy
#define SDL_memset memset
#define SDL_memcmp memcmp
#define SDL_strlen strlen
#define SDL_strcmp strcmp
#define SDL_strncmp strncmp
#define SDL_snprintf snprintf
#define SDL_cos cos
#define SDL_sin sin
#define SDL_pow pow
#define SDL_log log
#define SDL_floor floor
#define SDL_fabs fabs
#define SDL_zero(x) memset(&(x), 0, sizeof((x)))
#define SDL_COMPILE_TIME_ASSERT(name, x) typedef int SDL_compile_time_assert_##name[(x) * 2 - 1]

static size_t lime_flight_modplug_strlcpy(char *dst, const char *src, size_t maxlen)
{
    size_t length = strlen(src);
    if (maxlen > 0)
    {
        size_t count = length < maxlen - 1 ? length : maxlen - 1;
        memcpy(dst, src, count);
        dst[count] = '\0';
    }
    return length;
}
#define SDL_strlcpy lime_flight_modplug_strlcpy

#define SDL_LIL_ENDIAN 1234
#define SDL_BIG_ENDIAN 4321
#if defined(__BYTE_ORDER__) && __BYTE_ORDER__ == __ORDER_BIG_ENDIAN__
#define SDL_BYTEORDER SDL_BIG_ENDIAN
#else
#define SDL_BYTEORDER SDL_LIL_ENDIAN
#endif

static inline Uint16 lime_flight_modplug_swap16(Uint16 x) { return (Uint16)((x << 8) | (x >> 8)); }
static inline Uint32 lime_flight_modplug_swap32(Uint32 x)
{
    return (x << 24) | ((x << 8) & 0x00FF0000u) | ((x >> 8) & 0x0000FF00u) | (x >> 24);
}
#if SDL_BYTEORDER == SDL_LIL_ENDIAN
#define SDL_SwapLE16(x) (x)
#define SDL_SwapLE32(x) (x)
#define SDL_SwapBE16(x) lime_flight_modplug_swap16(x)
#define SDL_SwapBE32(x) lime_flight_modplug_swap32(x)
#else
#define SDL_SwapLE16(x) lime_flight_modplug_swap16(x)
#define SDL_SwapLE32(x) lime_flight_modplug_swap32(x)
#define SDL_SwapBE16(x) (x)
#define SDL_SwapBE32(x) (x)
#endif

/* SDL_sound's generator, and the seed ModPlug_Init gives it */
#define SDL_rand lime_flight_modplug_rand
#define SDL_srand lime_flight_modplug_srand
int lime_flight_modplug_rand(void);
void lime_flight_modplug_srand(unsigned int seed);
#define SDL_GetPerformanceCounter() ((unsigned int)time(NULL))
#include <time.h>

#endif
