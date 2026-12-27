import haxe.crypto.Base64;
import haxe.io.BytesBuffer;
import openfl.display.Application;
import openfl.events.Event;
import openfl.media.Video;
import openfl.net.NetStream;
import sys.FileSystem;

class NativeVideoSamplingProbe
{
	static function main():Void
	{
		final storage = Sys.args()[0];
		final app = new Application();
		final window = app.createWindow(cast {
			title: "OpenFL native video sampling",
			width: 136,
			height: 64,
			storageRoot: storage,
			flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
		});
		final stage = window.stage;
		stage.color = 0x302040;
		final stream = new NetStream(null);
		final nearest = new Video(48, 48);
		final linear = new Video(48, 48);
		nearest.x = 8;
		linear.x = 80;
		nearest.y = linear.y = 8;
		linear.smoothing = true;
		nearest.attachNetStream(stream);
		linear.attachNetStream(stream);
		stage.addChild(nearest);
		stage.addChild(linear);
		stream.play(videoUrl());
		stream.pause();

		var step = 0;
		stage.addEventListener(Event.ENTER_FRAME, _ -> {
			switch (step)
			{
				case 0 if (nearest.videoWidth == 2 && linear.videoHeight == 2):
					if (nearest.videoHeight != 2 || linear.videoWidth != 2 || nearest.width != 48 || linear.height != 48)
						throw "The decoded size changed the logical Video surface.";
					nearest.clear();
					if (nearest.videoWidth != 2) throw "Video.clear detached the decoded source.";
					Sys.println("OPENFL_NATIVE_VIDEO_READY");
					step++;
				case 1 if (FileSystem.exists(storage + "/swap")):
					nearest.smoothing = true;
					linear.smoothing = false;
					Sys.println("OPENFL_NATIVE_VIDEO_SWAPPED");
					step++;
				case 2 if (FileSystem.exists(storage + "/close")):
					nearest.attachNetStream(null);
					if (nearest.videoWidth != 0 || linear.videoWidth != 2) throw "Detaching changed another surface's source.";
					stream.close();
					Sys.println("OPENFL_NATIVE_VIDEO_CLOSED");
					step++;
				case 3 if (FileSystem.exists(storage + "/dispose")):
					stream.dispose();
					Sys.println("OPENFL_NATIVE_VIDEO_DISPOSED");
					step++;
				case 4 if (FileSystem.exists(storage + "/finish")):
					step++;
					window.close();
				default:
			}
		});
		app.exec();
		if (step != 5) throw "The native Video sampler probe did not finish.";
		Sys.println("PASS native Video source ownership and sampling");
	}

	private static function videoUrl():String
	{
		final bytes = new BytesBuffer();
		bytes.addString("YUV4MPEG2 W2 H2 F1:1 Ip A1:1 C444\nFRAME\n");
		for (value in [16, 235, 16, 235]) bytes.addByte(value);
		for (_ in 0...8) bytes.addByte(128);
		return "data:video/x-yuv4mpeg;base64," + Base64.encode(bytes.getBytes());
	}
}
