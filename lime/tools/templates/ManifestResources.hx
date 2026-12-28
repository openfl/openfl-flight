import haxe.Resource;
::if coupled::
import openfl.text.FontType;
import openfl.utils.AssetLibrary;
import openfl.utils.AssetManifest;
import openfl.utils.AssetType;
import openfl.utils.Assets;
::else::
import lime.utils.AssetLibrary;
import lime.utils.AssetManifest;
import lime.utils.Assets;
import lime.utils.Preloader;
::end::

class ManifestResources
{
	::if coupled::
	// As stock's ManifestResources gives its preloaded libraries to Lime's preloader
	public static function preload(preloader:lime.utils.Preloader):Void
	{
		final names:Array<String> = ::libraries::;
		for (name in names) register(name);
		final startup:Array<String> = ::preload::;
		for (name in startup)
		{
			final library = lime.utils.Assets.getLibrary(name);
			if (library != null) preloader.addLibrary(library); else preloader.addLibraryName(name);
		}
		::if (!stockOpenFL)::
		#if js
		// As stock's ManifestResources registers each font asset with OpenFL: in the browser a font is read when its
		// library loads, so the loaded ones are registered when the preload completes, before the application starts
		preloader.onComplete.add(function()
		{
			for (name in names) registerLoadedFonts(name);
		}, false, 1);
		#end
		::end::
	}

	::if (!stockOpenFL)::
	#if js
	private static function registerLoadedFonts(name:String):Void
	{
		final library = lime.utils.Assets.getLibrary(name);
		if (library == null) return;
		// An OpenFL library made from a manifest wraps the Lime library that loads and caches its assets
		final proxy:lime.utils.AssetLibrary = (library is AssetLibrary) ? @:privateAccess (cast library : AssetLibrary).__proxy : null;
		final loaded = proxy != null ? proxy : library;
		for (id in library.list("FONT"))
		{
			if (!@:privateAccess loaded.cachedFonts.exists(id)) continue;
			final font = Assets.getFont(name + ":" + id, false);
			if (font != null && font.fontType == FontType.EMBEDDED) @:privateAccess font.__registerAssetFont();
		}
	}
	#end
	::end::
	::else::
	public static function init():Void
	{
		final names:Array<String> = ::libraries::;
		for (name in names) register(name);
	}

	public static function preload(preloader:Preloader):Void
	{
		final startup:Array<String> = ::preload::;
		for (name in startup) preloader.addLibraryName(name);
		preloader.load();
	}
	::end::

	private static function register(name:String):Void
	{
		final source = Resource.getString("flight-manifest-" + name);
		// As Lime's ManifestResources: a native application's assets are found from its own directory (the bundle's
		// Contents/Resources on macOS), wherever it is started from
		final manifest = AssetManifest.parse(source, #if sys lime.system.System.applicationDirectory #else null #end);
		::if coupled::
		#if sys
		// Lime's native manifest preloads only explicitly marked assets.
		if (manifest != null && manifest.assets != null)
			for (asset in manifest.assets)
				if (asset.preload == null) asset.preload = false;
		#end
		::end::
		final library = AssetLibrary.fromManifest(manifest);
		if (library == null) throw 'Invalid asset manifest for ${name}';
		Assets.registerLibrary(name, library);
		::if (coupled && !stockOpenFL)::
		#if sys
		for (asset in manifest.assets)
		{
			if (asset.type != AssetType.FONT) continue;
			final font = Assets.getFont(name + ":" + asset.id, false);
			if (font.fontType == FontType.EMBEDDED) @:privateAccess font.__registerAssetFont();
		}
		#end
		::elseif stockOpenFL::
		#if sys
		// As Lime's ManifestResources does for stock OpenFL: each font asset is registered with OpenFL as an
		// openfl.text.Font copied from Lime's, so text formats find it by name
		for (asset in manifest.assets)
		{
			if (asset.type != AssetType.FONT) continue;
			final font = new openfl.text.Font();
			@:privateAccess font.__fromLimeFont(lime.utils.Assets.getFont(name + ":" + asset.id, false));
			openfl.text.Font.registerFont(font);
		}
		#end
		::end::
	}
}
::if (embedded != null)::
#if sys
// Embedded assets, as Lime's ManifestResources embeds them on desktop and cpp
::foreach embedded::@:keep ::if (type == "image")::@:image("::sourcePath::") @:noCompletion class __ASSET__::flatName:: extends lime.graphics.Image {}
::elseif (type == "font")::@:font("::sourcePath::") @:noCompletion class __ASSET__::flatName:: extends lime.text.Font {}
::else::@:file("::sourcePath::") @:noCompletion class __ASSET__::flatName:: extends haxe.io.Bytes {}
::end::::end::
#end
::end::
