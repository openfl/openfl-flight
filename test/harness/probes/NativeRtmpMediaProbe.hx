import haxe.Timer;
import openfl.display.Application;
import openfl.events.NetStatusEvent;
import openfl.media.Video;
import openfl.net.NetConnection;
import openfl.net.NetStream;

class NativeRtmpMediaProbe
{
	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow(cast {
			width: 128,
			height: 96,
			background: 0x101010,
			flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
		});
		final connection = new NetConnection();
		final stream = new NetStream(connection);
		final video = new Video(76, 72);
		video.x = 8;
		video.y = 8;
		video.attachNetStream(stream);
		window.stage.addChild(video);
		final timeout = Timer.delay(() -> throw "Native RTMP media timed out.", 14000);
		stream.client = {
			finish: () -> {
				if (video.videoWidth != 19 || video.videoHeight != 18) throw "The RTMP video dimensions were lost.";
				if (Math.abs(stream.time - 0.1) > 0.001) throw "The RTMP video timestamp was lost.";
				timeout.stop();
				stream.close();
				connection.close();
				Sys.println("PASS native RTMP ScreenVideo and PCM playback");
				window.close();
			}
		};
		connection.addEventListener(NetStatusEvent.NET_STATUS, event -> {
			if (event.info.code == "NetConnection.Connect.Success") stream.play("stream");
			else if (event.info.code != "NetConnection.Connect.Closed") throw event.info.description;
		});
		connection.connect(Sys.args()[0], "fixture");
		if (app.exec() != 0) throw "The native RTMP media application failed.";
	}
}
