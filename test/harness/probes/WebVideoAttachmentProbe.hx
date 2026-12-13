import openfl.media.Video;
import openfl.net.NetStream;

@:access(openfl.net.NetStream)
class WebVideoAttachmentProbe
{
	static function main():Void
	{
		final video = new Video(80, 60);
		final stream = new NetStream(null);
		final element:Dynamic = stream.__video;
		var metadataCalls = 0;
		var metadataMatches = false;
		stream.client = {
			onMetaData: (info:Dynamic) -> {
				metadataCalls++;
				metadataMatches = info.width == 320 && info.height == 240 && info.duration == 2.5
					&& video.videoWidth == 320 && video.videoHeight == 240;
			}
		};

		video.attachNetStream(stream);
		if (element.plays != 1 || video.videoWidth != 0 || video.videoHeight != 0 || metadataCalls != 0)
			throw "Attaching an unloaded stream did not start playback with empty dimensions.";
		stream.play("clip.webm");
		element.receiveMetadata(320, 240, 2.5);
		if (element.plays != 2 || metadataCalls != 1 || !metadataMatches || video.width != 80 || video.height != 60)
			throw "The metadata callback did not report the intrinsic dimensions while preserving the display size.";

		video.clear();
		if (video.videoWidth != 320 || video.videoHeight != 240) throw "Video.clear removed intrinsic dimensions.";
		video.attachNetStream(null);
		if (video.videoWidth != 0 || video.videoHeight != 0 || element.src != "clip.webm" || element.pauses != 0)
			throw "Video detachment stopped or released the borrowed NetStream element.";

		video.attachNetStream(stream);
		if (video.videoWidth != 320 || video.videoHeight != 240 || element.plays != 3)
			throw "Reattaching the same stream lost its metadata or playback.";
		stream.close();
		video.attachNetStream(stream);
		if (element.plays != 3 || element.pauses != 1) throw "Attaching a closed stream restarted it.";
		stream.play("next.webm");
		video.attachNetStream(stream);
		if (element.src != "next.webm" || element.plays != 5) throw "An open stream could not be reattached after replay.";
		trace("PASS browser Video attachment, intrinsic dimensions, and metadata");
	}
}
