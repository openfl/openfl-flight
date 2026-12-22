// C entry points over Lime 8.4.0-rc.1's CameraCapture, in place of its CFFI bindings (CameraCaptureBindings.cpp), for
// lime-flight's host (native/camera). The device list and properties are given as stock's bindings give them.
#include <media/CameraCapture.h>
#include <stdlib.h>
#include <string.h>
#include <string>

using namespace lime;

extern "C" {

	int lime_camera_is_supported (void) {

		return CameraCapture::IsSupported () ? 1 : 0;

	}


	int lime_camera_get_permission_status (void) {

		return CameraCapture::GetPermissionStatus ();

	}


	void lime_camera_request_permission (void) {

		CameraCapture::RequestPermission ();

	}


	// One record per camera, its id, name and position split by 0x1F, and the records by 0x1E, as stock's bindings
	// give them; a malloc'd, null-terminated string the caller frees, or null where cameras cannot be listed
	char* lime_camera_get_devices (int* length) {

		std::vector<CameraDeviceInfo> devices;
		if (!CameraCapture::GetDevices (&devices)) return 0;

		std::string result;

		for (size_t i = 0; i < devices.size (); i++) {

			if (i > 0) result += '\x1E';
			result += devices[i].id;
			result += '\x1F';
			result += devices[i].name;
			result += '\x1F';
			result += (char)('0' + (int)devices[i].position);

		}

		char* text = (char*)malloc (result.size () + 1);
		if (!text) return 0;
		memcpy (text, result.c_str (), result.size () + 1);
		if (length) *length = (int)result.size ();
		return text;

	}


	void* lime_camera_open (const char* id, int width, int height, double frameRate) {

		return CameraCapture::Open (id && id[0] ? id : NULL, width, height, frameRate);

	}


	void lime_camera_release (void* handle) {

		delete (CameraCapture*)handle;

	}


	void lime_camera_close (void* handle) {

		((CameraCapture*)handle)->Close ();

	}


	// As stock's lime_camera_capture_get_property
	double lime_camera_get_property (void* handle, int property) {

		CameraCapture* capture = (CameraCapture*)handle;

		switch (property) {

			case 0: return capture->width;
			case 1: return capture->height;
			case 2: return capture->frameRate;
			case 3: return capture->frameWidth;
			case 4: return capture->frameHeight;
			case 5: return capture->frameLength;
			case 6: return capture->frameColorMatrix;
			case 7: return capture->frameFullRange ? 1 : 0;
			case 8: return capture->frameTime;
			default: return 0;

		}

	}


	int lime_camera_is_connected (void* handle) {

		return ((CameraCapture*)handle)->IsConnected () ? 1 : 0;

	}


	// data null with a length of 0 is stock's out-of-range buffer, which asks for the frame's length
	int lime_camera_read_frame (void* handle, int format, unsigned char* data, int length) {

		return ((CameraCapture*)handle)->ReadFrame ((VideoFrameFormat)format, data, data ? length : 0);

	}


	int lime_camera_start (void* handle) {

		return ((CameraCapture*)handle)->Start () ? 1 : 0;

	}


	void lime_camera_stop (void* handle) {

		((CameraCapture*)handle)->Stop ();

	}

}
