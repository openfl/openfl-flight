import lime.app.Application;
import lime.utils.AssetBundle;
import lime.utils.AssetLibrary;
import lime.utils.AssetManifest;
import lime.utils.Assets;
import lime.utils.Bytes;
import lime.utils.PackedAssetLibrary;
import lime.text.Font;

class LimeAssetLibraryProbe
{
	static function main():Void
	{
		final app = new Application();
		final manifest = new AssetManifest();
		manifest.assets.push({id: "greeting", type: "TEXT", path: "greeting.txt", preload: true, size: 5});
		#if html5
		final bundle = new AssetBundle();
		bundle.data.set("greeting.txt", haxe.io.Bytes.ofString("hello"));
		bundle.data.set("library.json", haxe.io.Bytes.ofString(manifest.serialize()));
		final library = AssetLibrary.fromBundle(bundle);
		#if lime_flight
		final font = new EmbeddedNotoSans();
		if (font.name != "Noto Sans" || font.src == null || !js.Syntax.code("document.fonts.has({0})", font.src))
			throw "Flight did not register the embedded font face.";
		if (font.getGlyph("A") != -1 || font.getGlyphs("A") != null)
			throw "Browser Lime does not expose native glyph indices.";
		#end
		#else
		final root = Sys.args()[0];
		sys.io.File.saveContent(root + "/greeting.txt", "hello");
		manifest.rootPath = root;
		final library = AssetLibrary.fromManifest(manifest);
		final font = new EmbeddedNotoSans();
		checkPacked(root, app);
		if (font.name != "Noto Sans Regular" || font.unitsPerEM != 1000 || font.numGlyphs != 3246 || font.ascender != 1069)
			throw "Embedded font metrics differ from reference Lime.";
		#end

		Assets.registerLibrary("sample", library);
		if (!Assets.exists("sample:greeting", TEXT) || Assets.getText("sample:greeting") != "hello") throw "No registered text.";
		if (!Assets.hasLibrary("sample")) throw "Registered library missing.";
		var complete = 0;
		app.preloader.onComplete.add(() -> complete++);
		app.preloader.addLibrary(library);
		app.preloader.load();
		#if !html5
		final deadline = haxe.Timer.stamp() + 3;
		while (!app.preloader.complete && haxe.Timer.stamp() < deadline)
		{
			app.onUpdate.dispatch(10);
			#if (lime_flight && target.threaded)
			sys.thread.Thread.current().events.progress();
			#end
			Sys.sleep(0.01);
		}
		#end
		if (!app.preloader.complete || complete != 1) throw "Preloader missed completion.";
		Assets.unloadLibrary("sample");
		if (Assets.hasLibrary("sample")) throw "Unloaded library still registered.";
		#if html5
		js.Browser.document.body.dataset.flightApp = "pass";
		#else
		Sys.println("PASS Lime registered and packed libraries, preload and embedded font metrics");
		#end
	}

	#if !html5
	static function checkPacked(root:String, app:Application):Void
	{
		final bytes = Bytes.ofString("a packed asset").compress(GZIP);
		sys.io.File.saveBytes(root + "/packed.bin", bytes);
		final manifest = new AssetManifest();
		manifest.rootPath = root;
		manifest.libraryType = "lime.utils.PackedAssetLibrary";
		manifest.libraryArgs = ["packed.bin", "gzip"];
		manifest.assets.push({id: "packed", type: "TEXT", position: 0, length: bytes.length, preload: true});
		final library = PackedAssetLibrary.fromManifest(manifest);
		final pending = library.load();
		pending.onError(error -> throw Std.string(error));
		final deadline = haxe.Timer.stamp() + 3;
		while (!pending.isComplete && haxe.Timer.stamp() < deadline)
		{
			app.onUpdate.dispatch(10);
			pending.ready(0);
			Sys.sleep(0.01);
		}
		if (!pending.isComplete || library.getText("packed") != "a packed asset") throw "Packed asset did not decode.";
	}
	#end

}

#if (!html5 || lime_flight)
@:font("openfl/assets/fonts/NotoSans-Regular.ttf")
private class EmbeddedNotoSans extends Font {}
#end
