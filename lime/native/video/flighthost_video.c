#include "flighthost_video.h"

#include <stdlib.h>
#include <string.h>

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) flighthost_video_##name
#include <hl.h>
#endif

/* Lime's VideoDecoder (native/thirdparty/lime/media/video/VideoDecoderApi.cpp) */
extern int lime_video_is_supported(void);
extern void *lime_video_create(void);
extern void lime_video_release(void *decoder);
extern void lime_video_close(void *decoder);
extern double lime_video_get_audio_time(void *decoder);
extern int lime_video_open(void *decoder, const char *path, int hardwareDecoding, int format, unsigned char *info, int length);
extern int lime_video_read_frame_info(void *decoder, unsigned char *data, int length);
extern int lime_video_read_audio(void *decoder, unsigned char *data, int length);
extern int lime_video_read_frame(void *decoder, unsigned char *data, int length, double time);
extern int lime_video_seek(void *decoder, double time, int accurate);
extern void lime_video_set_drop_late_frames(void *decoder, int value);

#if defined(__linux__) && !defined(__ANDROID__)
/* Lime's record of window contexts for texture frames (native/thirdparty/lime/graphics/opengl/OpenGLVideoBindings.cpp) */
extern void lime_video_gl_current_group(int group);
extern void lime_video_gl_group_gone(int group);
#else
static void lime_video_gl_current_group(int group) { (void)group; }
static void lime_video_gl_group_gone(int group) { (void)group; }
#endif

void flighthost_video_gl_current_group(int group) { lime_video_gl_current_group(group); }
void flighthost_video_gl_group_gone(int group) { lime_video_gl_group_gone(group); }

typedef struct
{
#ifdef OPENFL_HASHLINK
	/* The collector calls it as it frees the handle */
	void (*finalize)(void *);
#endif
	void *decoder;
} Video;

/* As Lime's finalizer of its CFFI pointer: the decoder is deleted, which closes it */
static void Finalize(void *handle)
{
	Video *video = (Video *)handle;
	if (video->decoder) lime_video_release(video->decoder);
	video->decoder = 0;
}

int flighthost_video_is_supported(void)
{
	return lime_video_is_supported();
}

void *flighthost_video_create(void)
{
	void *decoder = lime_video_create();
	if (!decoder) return 0;
#ifdef OPENFL_HASHLINK
	Video *video = (Video *)hl_gc_alloc_finalizer(sizeof(Video));
	if (!video)
	{
		lime_video_release(decoder);
		return 0;
	}
	video->finalize = Finalize;
#else
	Video *video = (Video *)calloc(1, sizeof(Video));
	if (!video)
	{
		lime_video_release(decoder);
		return 0;
	}
#endif
	video->decoder = decoder;
	return video;
}

void flighthost_video_release(void *handle)
{
	if (!handle) return;
	Finalize(handle);
#ifndef OPENFL_HASHLINK
	free(handle);
#endif
}

#define DECODER(handle) (((Video *)(handle))->decoder)

void flighthost_video_close(void *handle)
{
	if (handle && DECODER(handle)) lime_video_close(DECODER(handle));
}

double flighthost_video_get_audio_time(void *handle)
{
	return handle && DECODER(handle) ? lime_video_get_audio_time(DECODER(handle)) : 0;
}

int flighthost_video_open(void *handle, const unsigned char *path, int hardwareDecoding, int format, unsigned char *info, int length)
{
	if (!handle || !DECODER(handle) || !path) return 0;
	return lime_video_open(DECODER(handle), (const char *)path, hardwareDecoding, format, info, length);
}

int flighthost_video_read_frame_info(void *handle, unsigned char *data, int length)
{
	return handle && DECODER(handle) ? lime_video_read_frame_info(DECODER(handle), data, length) : 0;
}

/* Lime's VIDEO_READ_ERROR */
#define READ_ERROR -2

int flighthost_video_read_audio(void *handle, unsigned char *data, int length)
{
	return handle && DECODER(handle) ? lime_video_read_audio(DECODER(handle), data, length) : READ_ERROR;
}

int flighthost_video_read_frame(void *handle, unsigned char *data, int length, double time)
{
	return handle && DECODER(handle) ? lime_video_read_frame(DECODER(handle), data, length, time) : READ_ERROR;
}

int flighthost_video_seek(void *handle, double time, int accurate)
{
	return handle && DECODER(handle) ? lime_video_seek(DECODER(handle), time, accurate) : 0;
}

void flighthost_video_set_drop_late_frames(void *handle, int value)
{
	if (handle && DECODER(handle)) lime_video_set_drop_late_frames(DECODER(handle), value);
}

#ifdef OPENFL_HASHLINK
/* Loading the media framework, opening, seeking and closing start, wait for or end the decoder's threads, during which
   the collector may run, as Lime's bindings let it */
HL_PRIM bool HL_NAME(is_supported_hl)(void)
{
	hl_blocking(true);
	int supported = flighthost_video_is_supported();
	hl_blocking(false);
	return supported != 0;
}
DEFINE_PRIM_WITH_NAME(_BOOL, is_supported_hl, _NO_ARG, is_supported);
HL_PRIM vbyte *HL_NAME(create_hl)(void)
{
	hl_blocking(true);
	void *decoder = lime_video_create();
	hl_blocking(false);
	if (!decoder) return 0;
	Video *video = (Video *)hl_gc_alloc_finalizer(sizeof(Video));
	video->finalize = Finalize;
	video->decoder = decoder;
	return (vbyte *)video;
}
DEFINE_PRIM_WITH_NAME(_BYTES, create_hl, _NO_ARG, create);
HL_PRIM void HL_NAME(close_hl)(vbyte *handle)
{
	hl_blocking(true);
	flighthost_video_close(handle);
	hl_blocking(false);
}
DEFINE_PRIM_WITH_NAME(_VOID, close_hl, _BYTES, close);
HL_PRIM double HL_NAME(get_audio_time_hl)(vbyte *handle)
{
	return flighthost_video_get_audio_time(handle);
}
DEFINE_PRIM_WITH_NAME(_F64, get_audio_time_hl, _BYTES, get_audio_time);
HL_PRIM bool HL_NAME(open_hl)(vbyte *handle, vbyte *path, bool hardwareDecoding, int format, vbyte *info, int length)
{
	hl_blocking(true);
	int opened = flighthost_video_open(handle, path, hardwareDecoding ? 1 : 0, format, info, length);
	hl_blocking(false);
	return opened != 0;
}
DEFINE_PRIM_WITH_NAME(_BOOL, open_hl, _BYTES _BYTES _BOOL _I32 _BYTES _I32, open);
HL_PRIM bool HL_NAME(read_frame_info_hl)(vbyte *handle, vbyte *data, int length)
{
	return flighthost_video_read_frame_info(handle, data, length) != 0;
}
DEFINE_PRIM_WITH_NAME(_BOOL, read_frame_info_hl, _BYTES _BYTES _I32, read_frame_info);
HL_PRIM int HL_NAME(read_audio_hl)(vbyte *handle, vbyte *data, int length)
{
	return flighthost_video_read_audio(handle, data, length);
}
DEFINE_PRIM_WITH_NAME(_I32, read_audio_hl, _BYTES _BYTES _I32, read_audio);
HL_PRIM int HL_NAME(read_frame_hl)(vbyte *handle, vbyte *data, int length, double time)
{
	return flighthost_video_read_frame(handle, data, length, time);
}
DEFINE_PRIM_WITH_NAME(_I32, read_frame_hl, _BYTES _BYTES _I32 _F64, read_frame);
HL_PRIM bool HL_NAME(seek_hl)(vbyte *handle, double time, bool accurate)
{
	hl_blocking(true);
	int sought = flighthost_video_seek(handle, time, accurate ? 1 : 0);
	hl_blocking(false);
	return sought != 0;
}
DEFINE_PRIM_WITH_NAME(_BOOL, seek_hl, _BYTES _F64 _BOOL, seek);
HL_PRIM void HL_NAME(set_drop_late_frames_hl)(vbyte *handle, bool value)
{
	flighthost_video_set_drop_late_frames(handle, value ? 1 : 0);
}
DEFINE_PRIM_WITH_NAME(_VOID, set_drop_late_frames_hl, _BYTES _BOOL, set_drop_late_frames);
HL_PRIM void HL_NAME(gl_current_group_hl)(int group) { flighthost_video_gl_current_group(group); }
DEFINE_PRIM_WITH_NAME(_VOID, gl_current_group_hl, _I32, gl_current_group);
HL_PRIM void HL_NAME(gl_group_gone_hl)(int group) { flighthost_video_gl_group_gone(group); }
DEFINE_PRIM_WITH_NAME(_VOID, gl_group_gone_hl, _I32, gl_group_gone);
#endif
