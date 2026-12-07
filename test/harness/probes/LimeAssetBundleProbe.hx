import haxe.io.Bytes;
import lime.app.Application;
import lime.graphics.Image;
import lime.utils.AssetBundle;
import lime.utils.AssetCache;

class LimeAssetBundleProbe
{
	static function main():Void
	{
		final bytes = Bytes.ofHex("504b030414000000080000002100c959717019000000170000000a000000726561646d652e747874f338bc3227275f21ad283f57a124235521a9342f2527551100504b030414000000000000002100744ccf55040000000400000008000000646174612e62696e018000ff504b03041400000008000000210000000000020000000000000009000000656d7074792e7478740300504b0102140314000000080000002100c959717019000000170000000a0000000000000000000000800100000000726561646d652e747874504b0102140314000000000000002100744ccf550400000004000000080000000000000000000000800141000000646174612e62696e504b010214031400000008000000210000000000020000000000000009000000000000000000000080016b000000656d7074792e747874504b05060000000003000300a5000000940000000000");
		check(AssetBundle.fromBytes(bytes));
		check(AssetBundle.loadFromBytes(bytes).result());

		final cache = new AssetCache();
		if (cache.version != 42 || !cache.enabled) throw "Incorrect asset cache defaults.";
		cache.set("menu:title", FONT, "font");
		cache.set("menu:background", IMAGE, new Image());
		cache.set("game:title", FONT, "other font");
		if (!cache.exists("menu:title") || !cache.exists("menu:background", IMAGE) || cache.exists("menu:title", TEXT))
			throw "Incorrect cache type matching.";
		cache.clear("menu:");
		if (cache.exists("menu:title") || cache.exists("menu:background") || !cache.exists("game:title", FONT))
			throw "Cache prefix clear affected the wrong group.";
		cache.clear();
		if (cache.exists("game:title")) throw "Cache clear left a cached entry.";

		#if html5
		final source = new js.html.Blob([bytes.getData()]);
		final url = js.html.URL.createObjectURL(source);
		AssetBundle.loadFromFile(url).onError(error -> throw Std.string(error)).onComplete(bundle -> {
			js.html.URL.revokeObjectURL(url);
			check(bundle);
			js.Browser.document.body.dataset.flightApp = "pass";
		});
		#else
		final app = new Application();
		final path = Sys.args()[0];
		sys.io.File.saveBytes(path, bytes);
		check(AssetBundle.fromFile(path));
		final pending = AssetBundle.loadFromFile(path);
		pending.onError(error -> throw Std.string(error));
		final deadline = haxe.Timer.stamp() + 3;
		while (!pending.isComplete && haxe.Timer.stamp() < deadline)
		{
			app.onUpdate.dispatch(10);
			pending.ready(0);
			Sys.sleep(0.01);
		}
		check(pending.result());
		Sys.println("PASS Lime ZIP bundle loading, entry order and typed cache clearing");
		#end
	}

	static function check(bundle:AssetBundle):Void
	{
		if (bundle == null || bundle.paths.join(",") != "readme.txt,data.bin,empty.txt" || !bundle.data.exists("empty.txt")
			|| bundle.data.get("readme.txt").toString() != "Héllo from the bundle!"
			|| bundle.data.get("data.bin").toHex() != "018000ff")
			throw "Asset bundle entries changed during extraction.";
		final empty = bundle.data.get("empty.txt");
		#if sys
		if (empty != null) throw "Native Lime treats an empty compressed entry as null.";
		#else
		if (empty == null || empty.length != 0) throw "Browser Lime preserves an empty compressed entry.";
		#end
	}
}
