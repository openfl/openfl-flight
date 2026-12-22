// C entry points over Lime 8.4.0-rc.1's VideoDecoder, in place of its CFFI bindings (VideoDecoderBindings.cpp),
// for lime-flight's host (native/video). The decoder's info and last frame's details are written as doubles, in the
// order Lime's VideoDecoder.hx reads them.
#include <media/VideoDecoder.h>
#include <string.h>

using namespace lime;

extern "C" {

	int lime_video_is_supported (void) {

		return VideoBackend::IsSupported () ? 1 : 0;

	}


	void* lime_video_create (void) {

		// Loading the platform's media framework the first time can take a while, such as GStreamer scanning its plugins
		VideoBackend* backend = VideoBackend::Create ();
		if (!backend) return 0;
		return new VideoDecoder (backend);

	}


	void lime_video_release (void* handle) {

		delete (VideoDecoder*)handle;

	}


	void lime_video_close (void* handle) {

		((VideoDecoder*)handle)->Close ();

	}


	double lime_video_get_audio_time (void* handle) {

		return ((VideoDecoder*)handle)->audioTime;

	}


	static const int INFO_COUNT = 12;

	// audioChannels, audioSampleRate, audioUnsupported, duration, frameRate, hasAudio, hasVideo, height,
	// pixelAspectRatio, rotation, videoUnsupported, width
	int lime_video_open (void* handle, const char* path, int hardwareDecoding, int format, unsigned char* info, int length) {

		VideoDecoder* decoder = (VideoDecoder*)handle;
		if (!decoder->Open (path ? path : "", hardwareDecoding != 0, (VideoFrameFormat)format)) return 0;
		if (!info || length < INFO_COUNT * (int)sizeof (double)) return 1;

		const VideoStreamInfo& stream = decoder->info;
		double values[INFO_COUNT] = {
			(double)stream.audioChannels,
			(double)stream.audioSampleRate,
			stream.audioUnsupported ? 1.0 : 0.0,
			stream.duration,
			stream.frameRate,
			stream.hasAudio ? 1.0 : 0.0,
			stream.hasVideo ? 1.0 : 0.0,
			(double)stream.height,
			stream.pixelAspectRatio,
			(double)stream.rotation,
			stream.videoUnsupported ? 1.0 : 0.0,
			(double)stream.width
		};
		memcpy (info, values, sizeof (values));
		return 1;

	}


	static const int FRAME_INFO_COUNT = 9;

	// The last frame's details, as VideoDecoderBindings.cpp writes them
	int lime_video_read_frame_info (void* handle, unsigned char* data, int length) {

		VideoDecoder* decoder = (VideoDecoder*)handle;
		if (!data || length < FRAME_INFO_COUNT * (int)sizeof (double)) return 0;

		double info[FRAME_INFO_COUNT] = {
			(double)decoder->frameColorMatrix,
			(double)decoder->droppedFrames,
			decoder->frameDuration,
			decoder->frameFullRange ? 1.0 : 0.0,
			(double)decoder->frameHeight,
			(double)decoder->frameLength,
			(double)decoder->frameTexture,
			decoder->frameTime,
			(double)decoder->frameWidth
		};

		memcpy (data, info, sizeof (info));
		return 1;

	}


	int lime_video_read_audio (void* handle, unsigned char* data, int length) {

		// An empty buffer reads nothing, as Lime's binding reads it
		static unsigned char none;
		if (length < 0 || (!data && length > 0)) return VIDEO_READ_ERROR;
		return ((VideoDecoder*)handle)->ReadAudio (data ? data : &none, length);

	}


	int lime_video_read_frame (void* handle, unsigned char* data, int length, double time) {

		// Without room, the frame's details are read and it stays queued, as with no buffer
		if (!data || length <= 0) return ((VideoDecoder*)handle)->ReadFrame (NULL, 0, time);
		return ((VideoDecoder*)handle)->ReadFrame (data, length, time);

	}


	int lime_video_seek (void* handle, double time, int accurate) {

		return ((VideoDecoder*)handle)->Seek (time, accurate != 0) ? 1 : 0;

	}


	void lime_video_set_drop_late_frames (void* handle, int value) {

		((VideoDecoder*)handle)->dropLateFrames = value != 0;

	}

}
