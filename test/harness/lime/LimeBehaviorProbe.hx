import haxe.Json;
import lime.app.Application;
import lime.app.Future;
import lime.app.Promise;
import lime.graphics.Image;
import lime.graphics.ImageType;
import lime.graphics.PixelFormat;
import lime.math.Rectangle;
import lime.math.Vector2;
import lime.media.AudioBuffer;
import lime.media.AudioSource;
import lime.net.HTTPRequest;
import lime.system.Clipboard;
import lime.system.System;
import lime.ui.Window;
import lime.utils.ArrayBuffer;
import lime.utils.AssetBundle;
import lime.utils.AssetLibrary;
import lime.utils.AssetManifest;
import lime.utils.Assets;
import lime.utils.BytePointer;
import lime.utils.Bytes;
import lime.utils.DataPointer;
import lime.utils.DataView;
import lime.utils.UInt8Array;

class LimeBehaviorProbe
{
	static function main():Void
	{
		#if harness_lime_capture
		harness.CaptureProvenance.requireLimeReference();
		#end
		final observations:Dynamic = {
			async: observeAsync(),
			assets: observeAssets(),
			bytes: observeBytes(),
			image: observeImage(),
			audio: observeAudio()
		};

		#if (hl || cpp || html5)
		final app = new Application();
		final window = app.createWindow({title: "Lime fixture", width: 96, height: 64, resizable: true, hidden: true});
		observations.window = observeWindow(window);
		observations.system = observeSystem();

		#if (js && html5)
		final origin = js.Browser.window.location.origin;
		#else
		final origin = Sys.args()[0];
		#end
		observeHTTP(origin, results -> {
			observations.http = results;
			report(observations);
			window.close();
		});
		#if !js
		app.exec();
		#end
		#else
		observations.system = observeSystem();
		report(observations);
		#end
	}

	static function observeAsync():Dynamic
	{
		final source = new Promise<Int>();
		final receiver = new Promise<Int>();
		final chained = receiver.completeWith(source.future).future.then(value -> Future.withValue(value + 2));
		final progress = [];
		final completed = [];
		final errors = [];
		receiver.future.onProgress((loaded, total) -> progress.push([loaded, total]));
		chained.onComplete(value -> completed.push(value));
		final pending = [chained.isComplete, chained.isError];
		source.progress(3, 8);
		source.complete(40);
		chained.onComplete(value -> completed.push(value));
		final failure = Future.withError("rejected").then((value:Int) -> Future.withValue(value + 1));
		failure.onError(error -> errors.push(Std.string(error)));
		return {
			pending: pending,
			progress: progress,
			completed: completed,
			value: chained.result(0),
			failed: failure.isError,
			errors: errors
		};
	}

	static function observeAssets():Dynamic
	{
		final manifest = new AssetManifest();
		manifest.name = "fixture";
		manifest.rootPath = "payload";
		manifest.assets.push({id: "greeting", path: "note.txt", type: "TEXT", preload: true});
		final serialized = manifest.serialize();
		final decoded = AssetManifest.fromBytes(Bytes.ofString(serialized), "outer");
		final bundle = new AssetBundle();
		bundle.data.set("library.json", haxe.io.Bytes.ofString(serialized));
		bundle.data.set("note.txt", haxe.io.Bytes.ofString("hello"));
		final library = AssetLibrary.fromBundle(bundle);
		Assets.registerLibrary("behavior", library);
		final result = {
			version: Json.parse(serialized).version,
			root: decoded.rootPath,
			id: decoded.assets[0].id,
			list: library.list("TEXT"),
			wrongType: Assets.exists("behavior:greeting", IMAGE),
			registered: Assets.hasLibrary("behavior"),
			text: Assets.getText("behavior:greeting"),
			loaded: Assets.loadText("behavior:greeting").result(0),
			missing: Assets.exists("behavior:missing")
		};
		Assets.unloadLibrary("behavior");
		return {values: result, afterUnload: Assets.hasLibrary("behavior")};
	}

	static function observeBytes():Dynamic
	{
		final bytes:Bytes = haxe.io.Bytes.ofHex("0102030405060708");
		final values = UInt8Array.fromBytes(bytes, 2, 4);
		values[1] = 0xAA;
		final buffer = new ArrayBuffer(8);
		final view = new DataView(buffer, 2, 4);
		final array = new UInt8Array(buffer);
		final sub:UInt8Array = values.subarray(1, 3);
		view.setUint16(0, 0x2345, false);
		view.setUint16(2, 0x6789, true);
		final address:DataPointer = bytes;
		final offset:DataPointer = new BytePointer(bytes, 3);
		return {
			bytes: bytes.toHex(),
			sub: sub.toBytes().toHex(),
			view: [view.byteOffset, view.byteLength, view.getUint16(0, false), view.getUint16(2, true)],
			buffer: array.toBytes().toHex(),
			offset: address != 0 ? offset == address + 3 : offset == 0
		};
	}

	static function observeImage():Dynamic
	{
		final image = new Image(null, 0, 0, 4, 3, 0x17293BFF, DATA);
		image.fillRect(new Rectangle(1, 1, 2, 2), 0x8D672340, RGBA32);
		final copy = image.clone();
		image.setPixel32(1, 1, 0xAABBCCDD, RGBA32);
		final destination = new Image(null, 0, 0, 2, 2, 0, DATA);
		destination.copyPixels(copy, new Rectangle(1, 1, 2, 2), new Vector2());
		return {
			size: [image.width, image.height],
			colors: [image.getPixel32(0, 0, RGBA32), image.getPixel32(1, 1, RGBA32), copy.getPixel32(1, 1, RGBA32)],
			copy: [destination.getPixel32(0, 0, RGBA32), destination.getPixel32(1, 1, RGBA32)]
		};
	}

	static function observeAudio():Dynamic
	{
		final buffer = new AudioBuffer();
		buffer.bitsPerSample = 16;
		buffer.channels = 1;
		buffer.sampleRate = 8000;
		buffer.data = UInt8Array.fromBytes(haxe.io.Bytes.ofHex("00007F007FFF80FF"));
		final pcm = buffer.data.toBytes().toHex();
		#if (hl || cpp || html5)
		final source = new AudioSource(null, 4, 120, 2);
		source.buffer = buffer;
		final complete = [];
		source.onComplete.add(() -> complete.push("complete"), true);
		source.onComplete.dispatch();
		source.onComplete.dispatch();
		final sourceState = {
			offset: source.offset,
			length: source.length,
			loops: source.loops,
			gain: source.gain,
			sameBuffer: source.buffer == buffer,
			complete: complete
		};
		source.dispose();
		#end
		buffer.dispose();
		return {
			format: [buffer.bitsPerSample, buffer.channels, buffer.sampleRate],
			pcm: pcm,
			disposed: buffer.data == null ? null : buffer.data.toBytes().toHex(),
			source: #if (hl || cpp || html5) sourceState #else null #end
		};
	}

	static function observeSystem():Dynamic
	{
		final events = [];
		final updated = () -> events.push(Clipboard.text);
		Clipboard.onUpdate.add(updated);
		Clipboard.text = "fixture α";
		Clipboard.text = "fixture α";
		Clipboard.text = "fixture β";
		Clipboard.onUpdate.remove(updated);
		final start = System.getTimer();
		return {
			endianness: Std.string(System.endianness),
			timerForward: System.getTimer() >= start,
			clipboard: Clipboard.text,
			clipboardEvents: events
		};
	}

	#if (hl || cpp || html5)
	static function observeWindow(window:Window):Dynamic
	{
		final events = [];
		final listener = (width:Int, height:Int) -> events.push([width, height]);
		window.onResize.add(listener, true);
		window.onResize.dispatch(80, 40);
		window.onResize.dispatch(81, 41);
		final earlier = [window.width, window.height];
		window.title = "Updated fixture";
		return {
			size: earlier,
			title: window.title,
			resizable: window.resizable,
			events: events
		};
	}

	static function observeHTTP(origin:String, complete:Dynamic->Void):Void
	{
		final request = new HTTPRequest<String>(origin + "/text");
		request.enableResponseHeaders = true;
		request.load().onError(error -> throw error).onComplete(value -> {
			final header = Lambda.find(request.responseHeaders, value -> value.name.toLowerCase() == "x-fixture");
			final text = {
				value: value,
				data: request.responseData,
				status: request.responseStatus,
				header: header == null ? null : header.value
			};
			final failed = new HTTPRequest<Bytes>(origin + "/missing");
			failed.load().onComplete(_ -> throw "Expected the missing fixture to fail").onError(error -> {
				complete({text: text, missing: {status: failed.responseStatus, body: failed.responseData?.toHex(), error: Std.string(error)}});
			});
		});
	}
	#end

	static function report(observations:Dynamic):Void
	{
		final data = Json.stringify({
			reference: #if harness_lime_capture true #else false #end,
			target: #if hl "hl" #elseif cpp "cpp" #elseif js "chromium" #else "eval" #end,
			observations: observations
		});
		#if js
		final output = js.Browser.document.createPreElement();
		output.id = "lime-behavior";
		output.textContent = data;
		js.Browser.document.body.appendChild(output);
		#else
		Sys.println(data);
		#end
	}
}
