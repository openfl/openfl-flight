#ifndef FLIGHTHOST_VIDEO_H
#define FLIGHTHOST_VIDEO_H

#ifdef __cplusplus
extern "C" {
#endif

/*
	Lime 8.4's video decoder, over Lime's VideoDecoder and, on Linux, its GStreamer backend, which loads GStreamer as it
	is needed (native/thirdparty/lime/media/video). A decoder is a handle of flighthost_video_create's. On HashLink the
	collector frees it, as Lime's CFFI pointer is freed; elsewhere flighthost_video_release frees it.
*/

/* Whether the platform's media framework can be loaded */
int flighthost_video_is_supported(void);
/* A new decoder, or null where the platform's media framework can't be loaded */
void *flighthost_video_create(void);
/* Frees a decoder, closing it first; on HashLink the collector does */
void flighthost_video_release(void *handle);
void flighthost_video_close(void *handle);
double flighthost_video_get_audio_time(void *handle);
/*
	Opens path (UTF-8): 1, with the stream's details written into info as doubles (audioChannels, audioSampleRate,
	audioUnsupported, duration, frameRate, hasAudio, hasVideo, height, pixelAspectRatio, rotation, videoUnsupported,
	width), or 0
*/
int flighthost_video_open(void *handle, const unsigned char *path, int hardwareDecoding, int format, unsigned char *info, int length);
/* The last frame's details, as doubles, in the order Lime's VideoDecoder.hx reads them */
int flighthost_video_read_frame_info(void *handle, unsigned char *data, int length);
int flighthost_video_read_audio(void *handle, unsigned char *data, int length);
int flighthost_video_read_frame(void *handle, unsigned char *data, int length, double time);
int flighthost_video_seek(void *handle, double time, int accurate);
void flighthost_video_set_drop_late_frames(void *handle, int value);
/* lime._internal.flight.GLShareGroups, while video is in use: the current OpenGL context is one of `group`'s, and
   `group`'s last window has gone, so texture frames are freed on a context that shares them, as Lime does */
void flighthost_video_gl_current_group(int group);
void flighthost_video_gl_group_gone(int group);

#ifdef __cplusplus
}
#endif

#endif
