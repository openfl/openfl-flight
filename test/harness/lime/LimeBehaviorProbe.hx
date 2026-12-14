import haxe.Json;
import lime.app.Application;
import lime.app.Future;
import lime.app.Promise;
import lime.graphics.Image;
import lime.graphics.ImageType;
import lime.graphics.PixelFormat;
import lime.math.ColorMatrix;
import lime.math.Matrix3;
import lime.math.Rectangle;
import lime.math.Vector2;
import lime.math.Vector4;
import lime.media.AudioBuffer;
import lime.media.AudioSource;
#if (js && html5)
import lime.media.howlerjs.Howl;
#end
import lime.net.HTTPRequest;
import lime.net.URIParser;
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
import lime.utils.Float32Array;
import lime.utils.UInt8Array;

class LimeBehaviorProbe
{
	static inline final limeVersion = #if harness_lime_840 "8.4.0-rc.1" #else "8.3.2" #end;

	static function main():Void
	{
		#if harness_lime_capture
		#if harness_lime_840
		harness.CaptureProvenance.requireLimeReference("8.4.0-rc.1");
		#else
		harness.CaptureProvenance.requireLimeReference();
		#end
		#end
		final observations:Dynamic = {
			async: observeAsync(),
			assets: observeAssets(),
			bytes: observeBytes(),
			image: observeImage(),
			math: observeMath(),
			uri: observeURI(),
			audio: observeAudio(),
			tools: LimePackageBehavior.tools(),
			oauth: LimePackageBehavior.oauth()
		};

		#if (hl || cpp || html5)
		final app = new Application();
		final window = app.createWindow({title: "Lime fixture", width: 96, height: 64, resizable: true, hidden: true});
		observations.window = observeWindow(window);
		observations.system = observeSystem();
		final gl = window.context.webgl;
		if (gl == null) throw "The behavior fixture needs an OpenGL or WebGL window.";
		observations.gl = LimePackageBehavior.gl(gl);
		observations.glExtensions = LimePackageBehavior.glExtensions(gl);

		#if (hl || cpp)
		observations.openal = LimePackageBehavior.openal();
		observations.harfbuzz = LimePackageBehavior.harfbuzz();
		observations.cairo = LimePackageBehavior.cairo();
		observations.vorbis = LimePackageBehavior.vorbis();
		observations.curl = LimePackageBehavior.curl();
		observations.font = LimePackageBehavior.font();
		#elseif (js && html5)
		observations.howler = LimePackageBehavior.howler();
		#end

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

	static function observeMath():Dynamic
	{
		final frame = new Rectangle(3, 5, 11, 7);
		final overlap = new Rectangle();
		final sameRectangle = frame.intersection(new Rectangle(10, 0, 7, 10), overlap) == overlap;
		final edge = frame.intersection(new Rectangle(14, 5, 3, 4));

		final matrix = new Matrix3(1, 0, 0, 1, 3, 5);
		final storage:Float32Array = matrix;
		matrix.concat(new Matrix3(2, 0, 0, 4, 11, 13));
		final coefficients = [storage[0], storage[4], storage[6], storage[7]];
		storage[6] = -14;
		final vector = new Vector2();
		final sameVector = matrix.transformVector(new Vector2(2, 3), vector) == vector;
		final cross = new Vector4();
		new Vector4(1, 0, 0, 7).crossProduct(new Vector4(0, 1, 0, 8), cross);

		final color = new ColorMatrix();
		color.alphaOffset = 127.5;
		final copiedColor = color.clone();
		final alpha = color.getAlphaTable();
		final samples = [alpha[0], alpha[1], alpha[255]];
		color.alphaOffset = 0;
		final reusedAlpha = alpha == color.getAlphaTable();
		return {
			bounds: [overlap.x, overlap.y, overlap.width, overlap.height],
			touchingEdge: [edge.width, edge.height],
			rectangleOutput: sameRectangle,
			contains: [frame.contains(3, 5), frame.contains(14, 5)],
			coefficients: coefficients,
			transformed: [vector.x, vector.y],
			vectorOutput: sameVector,
			cross: [cross.x, cross.y, cross.z, cross.w],
			alpha: samples,
			clonedAlphaOffset: copiedColor.alphaOffset,
			reuseAlphaTable: reusedAlpha,
			updatedAlpha: alpha[1]
		};
	}

	static function observeURI():Dynamic
	{
		final uri = new URIParser("https://name@example.test:8443/path/file.txt?flag&a=one&a=%20#part/1");
		final relative = new URIParser("../assets/readme.txt");
		return {
			origin: [uri.protocol, uri.user, uri.password, uri.host, uri.port],
			path: [uri.directory, uri.file, uri.anchor],
			query: [for (pair in uri.queryArray) [pair.k, pair.v]],
			relative: [relative.protocol, relative.host, relative.directory, relative.file],
			relativeQueryMissing: relative.queryArray == null
		};
	}

	static function observeAudio():Dynamic
	{
		final buffer = new AudioBuffer();
		#if (js && html5)
		buffer.src = new Howl({src: ["fixture.wav"], preload: false});
		#end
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
			version: limeVersion,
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
