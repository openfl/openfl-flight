#include "openfl_modplug.h"

#include <string.h>

#include "libmodplug/modplug.h"

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) openfl_modplug_##name
#include <hl.h>
#endif

#ifdef __cplusplus
extern "C" {
#endif
int lime_flight_modplug_rand(void);
void lime_flight_modplug_srand(unsigned int value);
#ifdef __cplusplus
}
#endif

/* SDL_sound's generator (__Sound_rand), for libmodplug's volume and pan swing */
static unsigned long seed = 1;

int lime_flight_modplug_rand(void)
{
    seed = seed * 1103515245 + 12345;
    return (int)((seed / 65536) % 32768);
}

void lime_flight_modplug_srand(unsigned int value)
{
    seed = value;
}

static int initialized = 0;

void *openfl_modplug_load(const unsigned char *bytes, int length)
{
    if (!bytes || length <= 0)
        return NULL;
    if (!initialized)
    {
        /* SDL_sound initializes the decoder once, with Sound_Init */
        ModPlug_Init();
        initialized = 1;
    }

    /* SDL_sound_modplug.c's settings, with what Lime asks for: no format, rate or channels, so its defaults */
    ModPlug_Settings settings;
    memset(&settings, 0, sizeof(settings));
    settings.mFlags = MODPLUG_ENABLE_OVERSAMPLING;
    settings.mFlags |= MODPLUG_ENABLE_NOISE_REDUCTION | MODPLUG_ENABLE_MEGABASS | MODPLUG_ENABLE_SURROUND;
    settings.mReverbDepth = 30;
    settings.mReverbDelay = 100;
    settings.mBassAmount = 40;
    settings.mBassRange = 30;
    settings.mSurroundDepth = 20;
    settings.mSurroundDelay = 20;
    settings.mChannels = 2;
    settings.mBits = 16;
    settings.mFrequency = 44100;
    settings.mResamplingMode = MODPLUG_RESAMPLE_FIR;
    settings.mLoopCount = 0;
    return ModPlug_Load(bytes, length, &settings);
}

int openfl_modplug_read(void *module, unsigned char *buffer, int length)
{
    if (!module || !buffer || length <= 0)
        return 0;
    int read = ModPlug_Read((ModPlugFile *)module, buffer, length);
    return read < 0 ? 0 : read;
}

void openfl_modplug_unload(void *module)
{
    if (module)
        ModPlug_Unload((ModPlugFile *)module);
}

#ifdef OPENFL_HASHLINK
DEFINE_PRIM(_BYTES, load, _BYTES _I32);
DEFINE_PRIM(_I32, read, _BYTES _BYTES _I32);
DEFINE_PRIM(_VOID, unload, _BYTES);
#endif
