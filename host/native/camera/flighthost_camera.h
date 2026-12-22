#ifndef FLIGHTHOST_CAMERA_H
#define FLIGHTHOST_CAMERA_H

#ifdef __cplusplus
extern "C" {
#endif

/*
	Lime 8.4's camera capture, over Lime's CameraCapture and, on Linux, its GStreamer backend, which loads GStreamer as
	it is needed (native/thirdparty/lime/media/video). A capture is a handle of flighthost_camera_open's. On HashLink the
	collector frees it, as Lime's CFFI pointer is freed; elsewhere flighthost_camera_release frees it.
*/

/* Whether the platform's camera framework can be loaded */
int flighthost_camera_is_supported(void);
/* 0 undetermined, 1 granted and 2 denied */
int flighthost_camera_get_permission_status(void);
void flighthost_camera_request_permission(void);
/*
	The cameras, the default first, as Lime's bindings list them: id, name and position split by 0x1F, records by 0x1E.
	Copies up to length bytes into data and returns the list's whole length, or -1 where cameras cannot be listed.
*/
int flighthost_camera_get_devices(unsigned char *data, int length);
/* Opens the camera with id (UTF-8), or the default one when id is null or empty; null when it cannot */
void *flighthost_camera_open(const unsigned char *id, int width, int height, double frameRate);
/* Frees a capture, closing it first; on HashLink the collector does */
void flighthost_camera_release(void *handle);
void flighthost_camera_close(void *handle);
/* As Lime's lime_camera_capture_get_property */
double flighthost_camera_get_property(void *handle, int property);
int flighthost_camera_is_connected(void *handle);
/* data null asks for the frame's length, as Lime's binding does for a buffer out of range */
int flighthost_camera_read_frame(void *handle, int format, unsigned char *data, int length);
int flighthost_camera_start(void *handle);
void flighthost_camera_stop(void *handle);

#ifdef __cplusplus
}
#endif

#endif
