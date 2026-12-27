import haxe.crypto.Base64;
import haxe.io.BytesBuffer;
import openfl.display.Application;
import openfl.events.Event;
import openfl.events.NetStatusEvent;
import openfl.media.Video;
import openfl.net.NetStream;

class NativeVideoLifecycleProbe
{
	static function main():Void
	{
		final arguments = Sys.args();
		final address = arguments[1] ?? videoUrl();
		final app = new Application();
		final window = app.createWindow(cast {
			width: 128,
			height: 96,
			storageRoot: arguments[0],
			flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
		});
		final stream = new NetStream(null);
		final first = new Video(48, 32);
		final second = new Video(24, 24);
		first.deblocking = 5;
		second.smoothing = true;
		window.stage.addChild(first);
		window.stage.addChild(second);
		final expected = ["metadata", "start", "invalid-seek", "seek-start", "seek-complete", "stop", "complete", "failed", "metadata", "start"];
		final observed:Array<String> = [];
		final note = (event:String) -> {
			if (expected[observed.length] != event) throw "Unexpected Video event: " + event + " after " + observed;
			observed.push(event);
		};
		stream.client = {
			onMetaData: (info:Dynamic) -> {
				note("metadata");
				if (info.width != 2 || info.height != 2 || info.duration != 1) throw "Invalid Y4M metadata";
				if (observed.length == 1)
				{
					first.attachNetStream(stream);
					second.attachNetStream(stream);
				}
				if (second.videoWidth != 2 || second.videoHeight != 2 || first.width != 48 || first.deblocking != 5 || !second.smoothing)
					throw "Metadata did not preserve Video display state";
			},
			onPlayStatus: (info:Dynamic) -> {
				note("complete");
				if (info.code != "NetStream.Play.Complete" || info.duration != 1 || stream.time != 1) throw "Invalid Y4M completion";
				first.attachNetStream(null);
				if (first.videoWidth != 0 || second.videoWidth != 2) throw "Detachment changed a sibling surface";
				stream.play("data:video/x-yuv4mpeg;base64,WA==");
			}
		};
		stream.addEventListener(NetStatusEvent.NET_STATUS, event -> {
			switch (event.info.code)
			{
				case "NetStream.Play.Start":
					note("start");
					if (observed.length == expected.length)
					{
						var frames = 0;
						var verifyClose:Event->Void = null;
						verifyClose = _ -> {
							if (++frames < 2) return;
							window.stage.removeEventListener(Event.ENTER_FRAME, verifyClose);
							stream.close();
							if (second.videoWidth != 2 || stream.time != 0) throw "Closing Y4M discarded the displayed frame or kept its playhead";
							stream.dispose();
							if (second.videoWidth != 0) throw "Disposing Y4M retained the frame";
							window.close();
						};
						window.stage.addEventListener(Event.ENTER_FRAME, verifyClose);
					}
					else
					{
						stream.seek(2);
						stream.seek(0.5);
					}
				case "NetStream.Seek.InvalidTime":
					note("invalid-seek");
					if (event.info.level != "error" || event.info.details != 1) throw "Invalid seek range details";
				case "NetStream.SeekStart.Notify":
					note("seek-start");
				case "NetStream.Seek.Complete":
					note("seek-complete");
					if (stream.time != 0.5) throw "Paused seek did not update time";
					stream.resume();
				case "NetStream.Play.Stop":
					note("stop");
				case "NetStream.Play.Failed":
					note("failed");
					if (event.info.level != "error" || second.videoWidth != 0 || stream.time != 0) throw "Failed Y4M left stale state";
					stream.play(address);
				default:
					throw "Unexpected NetStream status " + event.info.code;
			}
		});
		final cancelled = new NetStream(null);
		cancelled.addEventListener(NetStatusEvent.NET_STATUS, event -> throw "A closed load emitted " + event.info.code);
		cancelled.play(videoUrl());
		cancelled.close();
		stream.play(address);
		stream.pause();
		app.exec();
		if (observed.length != expected.length) throw "Incomplete Y4M lifecycle: " + observed;
		Sys.println("PASS Y4M metadata, seek, completion, failure, and replay");
	}

	private static function videoUrl():String
	{
		final bytes = new BytesBuffer();
		bytes.addString("YUV4MPEG2 W2 H2 F4:1 Ip A1:1 C444\n");
		for (frame in 0...4)
		{
			bytes.addString("FRAME\n");
			for (_ in 0...4) bytes.addByte(frame < 2 ? 16 : 235);
			for (_ in 0...8) bytes.addByte(128);
		}
		return "data:video/x-yuv4mpeg;base64," + Base64.encode(bytes.getBytes());
	}
}
