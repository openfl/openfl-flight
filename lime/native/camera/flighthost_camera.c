#include "flighthost_camera.h"

#include <stdlib.h>
#include <string.h>

#ifdef OPENFL_HASHLINK
#define HL_NAME(name) flighthost_camera_##name
#include <hl.h>
#endif

/* Lime's CameraCapture (native/thirdparty/lime/media/video/CameraCaptureApi.cpp) */
extern int lime_camera_is_supported(void);
extern int lime_camera_get_permission_status(void);
extern void lime_camera_request_permission(void);
extern char *lime_camera_get_devices(int *length);
extern void *lime_camera_open(const char *id, int width, int height, double frameRate);
extern void lime_camera_release(void *capture);
extern void lime_camera_close(void *capture);
extern double lime_camera_get_property(void *capture, int property);
extern int lime_camera_is_connected(void *capture);
extern int lime_camera_read_frame(void *capture, int format, unsigned char *data, int length);
extern int lime_camera_start(void *capture);
extern void lime_camera_stop(void *capture);

typedef struct
{
#ifdef OPENFL_HASHLINK
	/* The collector calls it as it frees the handle */
	void (*finalize)(void *);
#endif
	void *capture;
} Camera;

/* As Lime's finalizer of its CFFI pointer: the capture is deleted, which closes it */
static void Finalize(void *handle)
{
	Camera *camera = (Camera *)handle;
	if (camera->capture) lime_camera_release(camera->capture);
	camera->capture = 0;
}

static void *Wrap(void *capture)
{
	if (!capture) return 0;
#ifdef OPENFL_HASHLINK
	Camera *camera = (Camera *)hl_gc_alloc_finalizer(sizeof(Camera));
	if (camera) camera->finalize = Finalize;
#else
	Camera *camera = (Camera *)calloc(1, sizeof(Camera));
#endif
	if (!camera)
	{
		lime_camera_release(capture);
		return 0;
	}
	camera->capture = capture;
	return camera;
}

#define CAPTURE(handle) (((Camera *)(handle))->capture)

int flighthost_camera_is_supported(void)
{
	return lime_camera_is_supported();
}

int flighthost_camera_get_permission_status(void)
{
	return lime_camera_get_permission_status();
}

void flighthost_camera_request_permission(void)
{
	lime_camera_request_permission();
}

int flighthost_camera_get_devices(unsigned char *data, int length)
{
	int total = 0;
	char *text = lime_camera_get_devices(&total);
	if (!text) return -1;
	if (data && length > 0) memcpy(data, text, total < length ? total : length);
	free(text);
	return total;
}

void *flighthost_camera_open(const unsigned char *id, int width, int height, double frameRate)
{
	return Wrap(lime_camera_open((const char *)id, width, height, frameRate));
}

void flighthost_camera_release(void *handle)
{
	if (!handle) return;
	Finalize(handle);
#ifndef OPENFL_HASHLINK
	free(handle);
#endif
}

void flighthost_camera_close(void *handle)
{
	if (handle && CAPTURE(handle)) lime_camera_close(CAPTURE(handle));
}

double flighthost_camera_get_property(void *handle, int property)
{
	return handle && CAPTURE(handle) ? lime_camera_get_property(CAPTURE(handle), property) : 0;
}

int flighthost_camera_is_connected(void *handle)
{
	return handle && CAPTURE(handle) ? lime_camera_is_connected(CAPTURE(handle)) : 0;
}

/* Lime's VIDEO_READ_ERROR */
#define READ_ERROR -2

int flighthost_camera_read_frame(void *handle, int format, unsigned char *data, int length)
{
	return handle && CAPTURE(handle) ? lime_camera_read_frame(CAPTURE(handle), format, data, length) : READ_ERROR;
}

int flighthost_camera_start(void *handle)
{
	return handle && CAPTURE(handle) ? lime_camera_start(CAPTURE(handle)) : 0;
}

void flighthost_camera_stop(void *handle)
{
	if (handle && CAPTURE(handle)) lime_camera_stop(CAPTURE(handle));
}

#ifdef OPENFL_HASHLINK
/* Loading the camera framework, listing, opening and closing cameras can take a moment, during which the collector may
   run, as Lime's bindings let it */
HL_PRIM bool HL_NAME(is_supported_hl)(void)
{
	hl_blocking(true);
	int supported = flighthost_camera_is_supported();
	hl_blocking(false);
	return supported != 0;
}
DEFINE_PRIM_WITH_NAME(_BOOL, is_supported_hl, _NO_ARG, is_supported);
HL_PRIM int HL_NAME(get_permission_status_hl)(void)
{
	return flighthost_camera_get_permission_status();
}
DEFINE_PRIM_WITH_NAME(_I32, get_permission_status_hl, _NO_ARG, get_permission_status);
HL_PRIM void HL_NAME(request_permission_hl)(void)
{
	flighthost_camera_request_permission();
}
DEFINE_PRIM_WITH_NAME(_VOID, request_permission_hl, _NO_ARG, request_permission);
HL_PRIM int HL_NAME(get_devices_hl)(vbyte *data, int length)
{
	hl_blocking(true);
	int total = flighthost_camera_get_devices(data, length);
	hl_blocking(false);
	return total;
}
DEFINE_PRIM_WITH_NAME(_I32, get_devices_hl, _BYTES _I32, get_devices);
HL_PRIM vbyte *HL_NAME(open_hl)(vbyte *id, int width, int height, double frameRate)
{
	hl_blocking(true);
	void *capture = lime_camera_open((const char *)id, width, height, frameRate);
	hl_blocking(false);
	return (vbyte *)Wrap(capture);
}
DEFINE_PRIM_WITH_NAME(_BYTES, open_hl, _BYTES _I32 _I32 _F64, open);
HL_PRIM void HL_NAME(close_hl)(vbyte *handle)
{
	hl_blocking(true);
	flighthost_camera_close(handle);
	hl_blocking(false);
}
DEFINE_PRIM_WITH_NAME(_VOID, close_hl, _BYTES, close);
HL_PRIM double HL_NAME(get_property_hl)(vbyte *handle, int property)
{
	return flighthost_camera_get_property(handle, property);
}
DEFINE_PRIM_WITH_NAME(_F64, get_property_hl, _BYTES _I32, get_property);
HL_PRIM bool HL_NAME(is_connected_hl)(vbyte *handle)
{
	return flighthost_camera_is_connected(handle) != 0;
}
DEFINE_PRIM_WITH_NAME(_BOOL, is_connected_hl, _BYTES, is_connected);
HL_PRIM int HL_NAME(read_frame_hl)(vbyte *handle, int format, vbyte *data, int length)
{
	return flighthost_camera_read_frame(handle, format, data, length);
}
DEFINE_PRIM_WITH_NAME(_I32, read_frame_hl, _BYTES _I32 _BYTES _I32, read_frame);
HL_PRIM bool HL_NAME(start_hl)(vbyte *handle)
{
	return flighthost_camera_start(handle) != 0;
}
DEFINE_PRIM_WITH_NAME(_BOOL, start_hl, _BYTES, start);
HL_PRIM void HL_NAME(stop_hl)(vbyte *handle)
{
	flighthost_camera_stop(handle);
}
DEFINE_PRIM_WITH_NAME(_VOID, stop_hl, _BYTES, stop);
#endif
