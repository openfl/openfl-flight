import haxe.io.Path;
import openfl.Lib;
import openfl.display.Application;
import openfl.display.Window;
import openfl.errors.IOError;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.events.ProgressEvent;
import openfl.media.Sound;
import openfl.net.URLRequest;
import openfl.utils.ByteArray;

class NativeSoundLoadingProbe
{
	static function main():Void
	{
		final path = Sys.args()[0];
		final base = Sys.args()[1];
		final backend = Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND");
		final app = new Application();
		final window = app.createWindow(cast {width: 32, height: 32, storageRoot: Path.directory(path), flightBackend: backend});

		final local = Sound.fromFile(path);
		checkDecoded(local);
		local.close();

		var rejected = false;
		try Sound.fromFile(path + ".missing") catch (_:IOError) rejected = true;
		if (!rejected) throw "Sound.fromFile did not report the missing file.";

		final bytes = ByteArray.fromFile(path);
		final input = new ByteArray();
		input.writeUTFBytes("prefix");
		input.writeBytes(bytes);
		input.writeUTFBytes("suffix");
		input.position = 6;
		final loaded = new Sound();
		final events:Array<String> = [];
		loaded.addEventListener(Event.OPEN, _ -> events.push("open"));
		loaded.addEventListener(ProgressEvent.PROGRESS, event -> {
			if (event.bytesLoaded != bytes.length || event.bytesTotal != bytes.length) throw "Incorrect decoded-byte progress.";
			events.push("progress");
		});
		loaded.addEventListener(Event.COMPLETE, _ -> events.push("complete"));
		loaded.loadCompressedDataFromByteArray(input, bytes.length);
		checkDecoded(loaded);
		if (input.position != 6 || events.join(",") != "open,progress,complete")
			throw "Compressed audio consumed the input position or dispatched events out of order.";
		loaded.close();

		final deadline = Sys.time() + 12;
		Lib.current.addEventListener(Event.ENTER_FRAME, _ -> {
			if (Sys.time() > deadline) throw "Timed out waiting for Sound's native loading events.";
		});
		Sound.loadFromFiles([path + ".missing", path]).onError(error -> throw error).onComplete(sound -> {
			checkDecoded(sound);
			if (sound.url != null) throw "The file factory assigned the request URL.";
			sound.close();
			checkTransfer(window, base, bytes.length);
		});

		if (app.exec() != 0) throw "The native Sound loading app failed.";
		Sys.println('PASS native Sound factories, byte slicing, and cancelled HTTP replacement on $backend');
	}

	static function checkTransfer(window:Window, base:String, byteLength:Int):Void
	{
		final sound = new Sound();
		final stalled = base + "/stalled";
		final replacement = base + "/tone.wav";
		var starts = 0;
		var cancelAt:Float = 0;
		var finalProgress = false;
		sound.addEventListener(Event.OPEN, _ -> {
			if ((++starts == 1 && sound.url != stalled) || (starts == 2 && sound.url != replacement) || starts > 2)
				throw "Sound opened a request out of order.";
		});
		sound.addEventListener(ProgressEvent.PROGRESS, event -> {
			if (sound.url == stalled)
			{
				if (starts != 1 || event.bytesLoaded <= 0 || event.bytesLoaded >= event.bytesTotal)
					throw "The stalled audio body did not report partial progress.";
				cancelAt = event.bytesLoaded;
				sound.close();
				sound.load(new URLRequest(replacement));
			}
			else if (event.bytesLoaded == byteLength && event.bytesTotal == byteLength)
			{
				finalProgress = true;
			}
		});
		sound.addEventListener(IOErrorEvent.IO_ERROR, event -> throw event.text);
		sound.addEventListener(Event.COMPLETE, _ -> {
			if (sound.url != replacement || starts != 2 || cancelAt <= 0 || !finalProgress)
				throw "A stale audio callback reached the replacement request.";
			checkDecoded(sound);
			sound.close();
			window.close();
		});
		sound.load(new URLRequest(stalled));
	}

	static function checkDecoded(sound:Sound):Void
	{
		if (Math.abs(sound.length - 100) > 0.01 || sound.bytesLoaded != 0 || sound.bytesTotal != 0)
			throw "Native Sound did not decode the expected sample data or preserve public counters.";
	}
}
