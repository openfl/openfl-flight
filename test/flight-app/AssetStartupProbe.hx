import haxe.io.Bytes;
import openfl.utils.AssetLibrary;
import openfl.utils.AssetManifest;
import openfl.utils.AssetType;
import openfl.utils.Assets;
import openfl.utils.ByteArray;

#if ((js && html5 && flight_esm) || hl || cpp)
@:bitmap("../../assets/openfl.png")
private class StartupBitmap extends openfl.display.BitmapData {}
#end

class AssetStartupProbe
{
	static function main():Void
	{
		final root = #if js "assets" #else Sys.args()[0] #end;
		var manifest = new AssetManifest();
		manifest.rootPath = root;
		manifest.addText("preload.txt", "welcome");
		manifest.addBytes("lazy.txt", "delayed");
		manifest.assets[1].preload = false;
		final library = AssetLibrary.fromBytes(ByteArray.fromBytes(Bytes.ofString(manifest.serialize())));
		if (library == null || !library.exists("welcome", cast AssetType.TEXT)
			|| library.exists("welcome", cast AssetType.IMAGE) || library.getPath("delayed") != root + "/lazy.txt"
			|| !library.list(cast AssetType.TEXT).contains("welcome"))
			throw "The startup library did not resolve its manifest.";
		final invalid = AssetLibrary.loadFromBytes(ByteArray.fromBytes(Bytes.ofString("{")));
		if (!invalid.isError) throw "An invalid manifest did not fail through its Future.";
		Assets.registerLibrary("startup", library);
		#if js
		if (Assets.isLocal("startup:welcome", AssetType.TEXT))
			throw "A browser startup asset became local before loading.";
		#end

		Assets.loadLibrary("startup").onComplete(loaded -> {
			if (loaded != library || !Assets.isLocal("startup:welcome", AssetType.TEXT)
				|| Assets.getText("startup:welcome") != "OpenFL startup ✓\n")
				throw "The registered startup library did not preload its text.";
			#if js
			if (Assets.isLocal("startup:delayed", AssetType.BINARY))
				throw "An asset with preload disabled was fetched at startup.";
			#end

			final first = Assets.loadBytes("startup:delayed");
			final second = Assets.loadBytes("startup:delayed");
			first.onError(error -> throw error).onComplete(bytes -> second.onError(error -> throw error).onComplete(other -> {
				if (bytes != other || bytes.toString() != "deferred ü\n")
					throw "Concurrent startup asset requests did not share the resolved data.";
				Assets.unloadLibrary("startup");
				if (Assets.exists("startup:welcome") || Assets.getText("startup:welcome") != null)
					throw "The unloaded startup library is still visible.";
				Assets.loadText("startup:welcome").onComplete(_ -> throw "An unloaded library returned data.").onError(_ -> checkFactory(root));
			}));
		}).onError(error -> throw error);
	}

	static function checkFactory(root:String):Void
	{
		final path = root + "/library.json";
		#if sys
		final library = AssetLibrary.fromFile(path);
		if (library == null || !library.isLocal("startup-file", cast AssetType.TEXT))
			throw "The local manifest did not resolve beside its source file.";
		#end
		AssetLibrary.loadFromFile(path).onError(error -> throw error).onComplete(library -> {
			if (!library.exists("startup-file", cast AssetType.TEXT))
				throw "The asynchronous file factory skipped a manifest entry.";
			#if js
			checkEmbed();
			#else
			#if (hl || cpp)
			checkNativeEmbed();
			#end
			Sys.println("PASS startup assets, lazy loading, and unload");
			#end
		});
	}

	#if (js && html5 && flight_esm)
	static function checkEmbed():Void
	{
		var first:StartupBitmap = null;
		first = new StartupBitmap(7, 9, true, 0, loaded -> {
			if (loaded != first || first.width != 512 || first.height != 200 || first.rect.width != 512)
				throw "The embedded bitmap callback did not receive the populated instance.";
			final warm = new StartupBitmap(1, 1, false, 0, _ -> throw "A warm embedded bitmap called the decode callback.");
			if (warm.width != first.width || warm.height != first.height || warm.transparent)
				throw "The warm constructor did not return the cached image immediately.";
			first.setPixel32(0, 0, 0xFFAABBCC);
			first.dispose();
			if (warm.getPixel32(0, 0) != 0xFFAABBCC) throw "The cached bitmap did not retain its shared pixels.";
			js.Browser.document.body.setAttribute("data-asset-startup", "pass");
		});
		if (first.width != 0 || first.height != 0) throw "The cold browser embed initialized before decoding.";
	}
	#elseif (hl || cpp)
	static function checkNativeEmbed():Void
	{
		final first = new StartupBitmap(7, 9);
		final second = new StartupBitmap(1, 1, false, 0);
		if (first.width != 512 || first.height != 200 || first.rect.width != 512 || first.rect.height != 200
			|| !first.readable || !first.transparent || second.width != 512 || second.height != 200 || second.transparent)
			throw "A native embedded bitmap did not initialize synchronously.";

		final original = first.getPixel32(200, 100);
		if (original >>> 24 != 0x89 || second.getPixel32(200, 100) != original)
			throw "Native embedded bitmap pixels did not decode consistently.";
		first.setPixel32(200, 100, 0xFFAABBCC);
		if (first.getPixel32(200, 100) != 0xFFAABBCC || second.getPixel32(200, 100) != original)
			throw "Native embedded bitmap instances shared mutable pixels.";
		first.dispose();
		if (second.getPixel32(200, 100) != original || new StartupBitmap(0, 0).getPixel32(200, 100) != original)
			throw "Disposing an embedded bitmap changed another instance.";
		Sys.println("PASS native embedded bitmap construction and independent pixels");
	}
	#end
}
