import haxe.Resource;
import openfl.utils.AssetLibrary;
import openfl.utils.AssetManifest;
import openfl.utils.Assets;

class ManifestResources
{
	public static function load(ready:Void->Void):Void
	{
		final names:Array<String> = ::libraries::;
		var remaining = names.length;
		if (remaining == 0)
		{
			ready();
			return;
		}
		for (name in names)
		{
			final source = Resource.getString("flight-manifest-" + name);
			final manifest = AssetManifest.parse(source);
			final library = AssetLibrary.fromManifest(manifest);
			if (library == null) throw 'Invalid asset manifest for ${name}';
			Assets.registerLibrary(name, library);
		}
		for (name in names)
			Assets.loadLibrary(name).onError(error -> throw error).onComplete(_ -> {
				if (--remaining == 0) ready();
			});
	}
}
