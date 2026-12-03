import openfl.display.Sprite;
import openfl.media.Video;
import openfl.net.NetStream;

class NativeVideoSurfaceSmoke
{
	static function main():Void
	{
		final video = new Video(128, 96);
		if (video.width != 128 || video.height != 96 || video.videoWidth != 0 || video.videoHeight != 0 || video.smoothing || video.deblocking != 0)
			throw "Unexpected native Video surface defaults.";
		final container = new Sprite();
		video.x = 10;
		video.y = 20;
		video.scaleX = 2;
		video.scaleY = 3;
		container.addChild(video);
		final bounds = video.getBounds(container);
		if (bounds.x != 10 || bounds.y != 20 || bounds.width != 256 || bounds.height != 288)
			throw "The native Video surface did not contribute its transformed bounds.";
		video.width = 80;
		video.height = 60;
		video.smoothing = true;
		video.deblocking = 3;
		video.attachNetStream(new NetStream(null));
		video.clear();
		video.attachNetStream(null);
		if (video.width != 80 || video.height != 60 || video.scaleX != 1 || video.scaleY != 1
			|| !video.smoothing || video.deblocking != 3 || video.videoWidth != 0 || video.videoHeight != 0)
			throw "Native Video did not preserve surface state independently of its attached stream.";
		Sys.println("PASS native Video surface bounds, properties and stream attachment");
	}
}
