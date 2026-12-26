import lime.app.Application;
import lime.utils.AssetManifest;
import lime.utils.Bytes;

class LimeAssetManifestProbe
{
	static function main():Void
	{
		final manifest = new AssetManifest();
		manifest.name = "probe";
		manifest.rootPath = "inner";
		manifest.libraryType = "library.Type";
		manifest.libraryArgs = ["argument"];
		manifest.assets.push({id: "note", path: "note.txt", type: "TEXT"});
		final serialized = manifest.serialize();
		final encoded:Dynamic = haxe.Json.parse(serialized);
		if (encoded.version != 2 || !Std.isOfType(encoded.assets, String)) throw "Expected a serialized version 2 asset list.";
		check(AssetManifest.fromBytes(Bytes.ofString(serialized), "outer"), "outer/inner");
		check(AssetManifest.loadFromBytes(Bytes.ofString(serialized)).result(), "inner");
		if (AssetManifest.parse(null) != null || AssetManifest.parse("") != null || AssetManifest.fromBytes(null) != null)
			throw "Empty manifest input should return null.";
		encoded.version = 3;
		encoded.assets = manifest.assets;
		check(AssetManifest.parse(haxe.Json.stringify(encoded), "outer"), "outer/inner");
		#if lime_flight
		final location = lime._internal.flight.AssetManifestCodec.resolveFile("assets/demo.bundle/?revision=1", null);
		if (location.path != "assets/demo.bundle/library.json?revision=1" || location.rootPath != "assets/demo.bundle")
			throw "The manifest path lost its bundle name or query.";
		#end

		#if html5
		final url = js.html.URL.createObjectURL(new js.html.Blob([serialized], {type: "application/json"}));
		AssetManifest.loadFromFile(url, "browser").onError(error -> throw Std.string(error)).onComplete(result -> {
			js.html.URL.revokeObjectURL(url);
			check(result, "browser/inner");
			js.Browser.document.body.dataset.flightApp = "pass";
		});
		#else
		final directory = Sys.args()[0] + "/demo.bundle";
		sys.FileSystem.createDirectory(directory);
		sys.io.File.saveContent(directory + "/library.json", serialized);
		check(AssetManifest.fromFile(directory + "/"), directory + "/inner");
		final app = new Application();
		final pending = AssetManifest.loadFromFile(directory + "?revision=1", "explicit");
		pending.onError(error -> throw Std.string(error));
		final deadline = haxe.Timer.stamp() + 3;
		while (!pending.isComplete && haxe.Timer.stamp() < deadline)
		{
			app.onUpdate.dispatch(10);
			pending.ready(0);
			Sys.sleep(0.01);
		}
		check(pending.result(), "explicit/inner");
		Sys.println("PASS Lime manifest formats, bundle paths and file loading");
		#end
	}

	static function check(manifest:AssetManifest, root:String):Void
	{
		if (manifest == null || manifest.name != "probe" || manifest.rootPath != root || manifest.libraryType != "library.Type"
			|| manifest.libraryArgs.join(",") != "argument" || manifest.assets.length != 1
			|| manifest.assets[0].id != "note" || manifest.assets[0].path != "note.txt")
			throw "Manifest loading changed its metadata or asset entries.";
	}
}
