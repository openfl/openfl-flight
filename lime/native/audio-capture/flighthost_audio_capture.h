#ifndef FLIGHTHOST_AUDIO_CAPTURE_H
#define FLIGHTHOST_AUDIO_CAPTURE_H

#ifdef __cplusplus
extern "C" {
#endif

/*
	Lime 8.4's OpenAL capture (ALC's capture calls, which lime.media.AudioInput records with), over OpenAL Soft at
	Lime's pin, linked statically as stock links it (native/thirdparty/openal). Playback stays on Flight's mixer. A
	device is OpenAL's ALCdevice, closed with flighthost_audio_capture_close.
*/

/* Whether this platform records through OpenAL Soft */
int flighthost_audio_capture_is_supported(void);
/*
	alcGetString(device, param), copied into data up to length bytes. With no device, the device specifiers name every
	device, each ending in a null character, and an empty name ends the list; the copy then includes the terminators.
	Returns the whole length, or -1 where OpenAL gives nothing.
*/
int flighthost_audio_capture_get_string(void *device, int param, unsigned char *data, int length);
/* alcCaptureOpenDevice; name (UTF-8) null for the default device. Null when it cannot be opened */
void *flighthost_audio_capture_open(const unsigned char *name, int frequency, int format, int bufferSize);
int flighthost_audio_capture_close(void *device);
void flighthost_audio_capture_start(void *device);
void flighthost_audio_capture_stop(void *device);
/* alcCaptureSamples; the caller has checked data holds samples frames of the device's format */
void flighthost_audio_capture_samples(void *device, unsigned char *data, int samples);
/* alcGetIntegerv for one value, such as ALC_CAPTURE_SAMPLES or ALC_CONNECTED; 0 where OpenAL sets an error */
int flighthost_audio_capture_get_integer(void *device, int param);
int flighthost_audio_capture_get_error(void *device);
int flighthost_audio_capture_is_extension_present(void *device, const unsigned char *name);

#ifdef __cplusplus
}
#endif

#endif
