package openfl.text;

#if !flash
#if (js && flight_esm)
import flight.esm.Font as FlightFont;
import flight.esm.HostWeb as FlightHostWeb;
import flight.esm.types.font.Types.FontResource as FlightFontData;
import js.lib.Uint8Array;
import openfl.utils.Promise;
#elseif (flight >= "0.6.0" && (hl || cpp))
import flight.HostText.discoverSystemFontWithTextHost;
import flight.TextHost;
#end
#if ((js && flight_esm) || (flight >= "0.6.0" && (hl || cpp)))
import lime._internal.flight.EmbeddedFonts;
import lime._internal.flight.FontFamily;
import haxe.io.Bytes;
#end
import openfl.utils.ByteArray;
import openfl.utils.Future;
#if lime
import lime.text.Font as LimeFont;
#end

/**
	The Font class is used to manage embedded fonts in SWF files. Embedded
	fonts are represented as a subclass of the Font class. The Font class is
	currently useful only to find out information about embedded fonts; you
	cannot alter a font by using this class. You cannot use the Font class to
	load external fonts, or to create an instance of a Font object by itself.
	Use the Font class as an abstract base class.
**/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class Font #if lime extends LimeFont #end
{
	/**
		The name of an embedded font.
	**/
	public var fontName(get, set):String;

	/**
		The style of the font. This value can be any of the values defined in the
		FontStyle class.
	**/
	public var fontStyle:FontStyle;

	/**
		The type of the font. This value can be any of the constants defined in
		the FontType class.
	**/
	public var fontType:FontType;

	@:noCompletion private static var __fontByName:Map<String, Font> = new Map();
	@:noCompletion private static var __registeredFonts:Array<Font> = new Array();
	@:allow(openfl.text.TextField)
	@:noCompletion private static var __registryRevision:Int = 0;
	@:noCompletion private var __loadedFamily:String;
	#if ((js && flight_esm) || (flight >= "0.6.0" && (hl || cpp)))
	@:noCompletion private var __fullName:String;
	#end

	#if (flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private static var __desktopFontFamilies:Map<String, Bool> = new Map();
	@:noCompletion private var __fontName:String;
	@:noCompletion private var __loadedPath:String;
	#else
	@:noCompletion private var __flightFont:FlightFontData;
	#end
	@:noCompletion private var __initialized:Bool;

	#if openfljs
	@:noCompletion private static function __init__()
	{
		untyped Object.defineProperty(Font.prototype, "fontName", {
			get: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function () { return this.get_fontName (); }"),
			set: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function (v) { return this.set_fontName (v); }")
		});
	}
	#end

	public function new(name:String = null)
	{
		#if lime
		super(name);
		#end
		#if (flight >= "0.6.0" && (hl || cpp))
		__fontName = name;
		#else
		if (__flightFont == null)
			__flightFont = FlightFont.createFontResource(name);
		#end
	}

	/**
		Specifies whether to provide a list of the currently available embedded
		fonts.

		@param enumerateDeviceFonts Indicates whether you want to limit the list
									to only the currently available embedded
									fonts. If this is set to `true`
									then a list of all fonts, both device fonts
									and embedded fonts, is returned. If this is
									set to `false` then only a list of
									embedded fonts is returned.
		@return A list of available fonts as an array of Font objects.
	**/
	public static function enumerateFonts(enumerateDeviceFonts:Bool = false):Array<Font>
	{
		#if (lime && native)
		if (enumerateDeviceFonts)
		{
			var _allFonts = __registeredFonts.copy();
			var files = sys.FileSystem.readDirectory(lime.system.System.fontsDirectory);
			for (file in files)
			{
				if (file.toLowerCase().indexOf('.ttf') != -1) _allFonts.push(fromFile(lime.system.System.fontsDirectory + file));
			}

			// Automatically installed fonts are stored per user basis in an alternative location found
			// in the local appData path on Windows. In this case, we check if the path exists and add these
			// device fonts to the array.
			#if windows
			var alternateFontsDirectory = '${Sys.getEnv("LocalAppData")}\\Microsoft\\Windows\\Fonts';
			if (sys.FileSystem.exists(alternateFontsDirectory))
			{
				files = sys.FileSystem.readDirectory(alternateFontsDirectory);
				for (file in files)
				{
					if (file.toLowerCase().indexOf('.ttf') != -1) _allFonts.push(fromFile(alternateFontsDirectory + file));
				}
			}
			#end

			return _allFonts;
		}
		#end
		return __registeredFonts;
	}

	/**
		Creates a new Font from bytes (a haxe.io.Bytes or openfl.utils.ByteArray)
		synchronously. This means that the Font will be returned immediately (if
		supported).

		@param	bytes	A haxe.io.Bytes or openfl.utils.ByteArray instance
		@returns	A new Font if successful, or `null` if unsuccessful
	**/
	public static function fromBytes(bytes:ByteArray):Font
	{
		#if (js && flight_esm)
		if (bytes == null || bytes.length == 0) return new Font();
		final font = __createEmbeddedFont(bytes);
		#if lime
		// Lime's font reads the face and registers it with Flight under its name, the family
		if (!@:privateAccess font.__fromBytes(bytes)) return new Font();
		font.__flightFont.face = font.src;
		return font;
		#else
		try
		{
			final face = EmbeddedFonts.register(bytes, font.fontName);
			if (face == null) return new Font();
			font.__flightFont.face = face;
			return font;
		}
		catch (_:Dynamic)
		{
			return new Font();
		}
		#end
		#elseif (flight >= "0.6.0" && (hl || cpp))
		if (bytes == null || bytes.length == 0) return null;
		final font = __createEmbeddedFont(bytes);
		// Lime's font reads the face, as stock's does, and registers it with Flight under its name, the family
		if (!@:privateAccess font.__fromBytes(bytes)) return null;
		__desktopFontFamilies.set(font.fontName.toLowerCase(), true);
		return font;
		#else
		var font = new Font();
		#if lime
		font.__fromBytes(bytes);
		#end

		#if lime_cffi
		return (font.src != null) ? font : null;
		#else
		return font;
		#end
		#end
	}

	#if (js && flight_esm && npm_public_extras)
	@:keep @:noCompletion private static function __embeddedClass(encoded:String, encodedName:String, encodedWeight:String, encodedStyle:String,
			cff:Bool):Class<Font>
	{
		final bytes = haxe.crypto.Base64.decode(encoded);
		final font = fromBytes(ByteArray.fromBytes(bytes));
		if (font.__flightFont.face == null) throw "Invalid embedded font";
		final name = haxe.crypto.Base64.decode(encodedName).toString();
		if (name != "") font.fontName = name;
		final weight = haxe.crypto.Base64.decode(encodedWeight).toString().toLowerCase();
		final style = haxe.crypto.Base64.decode(encodedStyle).toString().toLowerCase();
		final numericWeight = Std.parseInt(weight);
		final bold = weight == "bold" || (numericWeight != null && numericWeight >= 600);
		final italic = style == "italic" || style == "oblique";
		font.fontStyle = bold ? (italic ? FontStyle.BOLD_ITALIC : FontStyle.BOLD) : (italic ? FontStyle.ITALIC : FontStyle.REGULAR);
		font.fontType = cff ? FontType.EMBEDDED_CFF : FontType.EMBEDDED;
		return js.Syntax.code("(function (base, initialize) {
			function EmbeddedFont() { base.call(this); initialize(this); }
			EmbeddedFont.prototype = Object.create(base.prototype);
			EmbeddedFont.prototype.constructor = EmbeddedFont;
			EmbeddedFont.prototype.__class__ = EmbeddedFont;
			EmbeddedFont.__super__ = base;
			return EmbeddedFont;
		})({0}, {1})", Font, function(instance:Font) {
			instance.__flightFont = font.__flightFont;
			instance.__loadedFamily = font.__loadedFamily;
			instance.fontStyle = font.fontStyle;
			instance.fontType = font.fontType;
		});
	}
	#end

	/**
		Creates a new Font from a file path synchronously. This means that the
		Font will be returned immediately (if supported).

		@param	path	A local file path containing a font
		@returns	A new Font if successful, or `null` if unsuccessful
	**/
	public static function fromFile(path:String):Font
	{
		if (path == null) return null;

		#if ((js && flight_esm) || (flight >= "0.6.0" && (hl || cpp)))
		final font = fromBytes(ByteArray.fromFile(path));
		#if (hl || cpp)
		if (font != null)
		{
			font.__loadedPath = path;
			@:privateAccess font.__fontPath = path;
		}
		#end
		return font;
		#else
		var font = new Font();
		#if lime
		font.__fromFile(path);
		#end

		#if lime_cffi
		return (font.src != null) ? font : null;
		#else
		return font;
		#end
		#end
	}

	#if false
	/**
		Specifies whether a provided string can be displayed using the
		currently assigned font.

		@param str The string to test against the current font.
		@return A value of `true` if the specified string can be fully
				displayed using this font.
	**/
	// @:noCompletion @:dox(hide) public function hasGlyphs (str:String):Bool;
	#end

	/**
		Creates a new Font from haxe.io.Bytes or openfl.utils.ByteArray data
		asynchronously. The font decoding will occur in the background.
		Progress, completion and error callbacks will be dispatched in the current
		thread using callbacks attached to a returned Future object.

		@param	bytes	A haxe.io.Bytes or openfl.utils.ByteArray instance
		@returns	A Future Font
	**/
	public static function loadFromBytes(bytes:ByteArray):Future<Font>
	{
		#if (js && flight_esm)
		if (bytes == null || bytes.length == 0) return cast Future.withError("Cannot load font from empty bytes");
		final font = __createEmbeddedFont(bytes);
		final data = new Uint8Array((bytes : Bytes).getData(), 0, bytes.length);
		final promise = new Promise<Font>();
		FlightFont.loadFontResourceFromBytes(FlightHostWeb.webHostFontLoading, font.__flightFont, data).then(function(_)
		{
			FlightHostWeb.clearCanvasTextShaperBackendCache(FlightHostWeb.webHostTextShaper);
			promise.complete(font);
			return null;
		}, function(error)
		{
			promise.error(error);
			return null;
		});
		return promise.future;
		#elseif (flight >= "0.6.0" && (hl || cpp))
		final font = fromBytes(bytes);
		return font != null ? Future.withValue(font) : cast Future.withError("Cannot load font from bytes");
		#else
		return cast Future.withError("Cannot load font from bytes");
		#end
	}

	/**
		Creates a new Font from a file path or web address asynchronously. The file
		load and font decoding will occur in the background.
		Progress, completion and error callbacks will be dispatched in the current
		thread using callbacks attached to a returned Future object.

		@param	path	A local file path or web address containing a font
		@returns	A Future Font
	**/
	public static function loadFromFile(path:String):Future<Font>
	{
		#if ((js && flight_esm) || (flight >= "0.6.0" && (hl || cpp)))
		final bytes = #if npm_esm_font NpmFontByteArray.loadFromFile(path) #else ByteArray.loadFromFile(path) #end;
		final future = bytes.then(loadFromBytes);
		#if (hl || cpp)
		return future.then(font -> {
			if (font != null) font.__loadedPath = path;
			return Future.withValue(font);
		});
		#else
		return future;
		#end
		#else
		return cast Future.withError("Cannot load font from file");
		#end
	}

	/**
		Creates a new Font from a font name asynchronously. The browser resolves
		CSS fonts and the native text host discovers installed font families.
		Progress, completion and error callbacks will be dispatched in the current
		thread using callbacks attached to a returned Future object.

		@param	path	A font name
		@returns	A Future Font
	**/
	public static function loadFromName(path:String):Future<Font>
	{
		#if (js && flight_esm)
		var font = new Font(path);
		var promise = new Promise<Font>();
		FlightFont.loadFontResourceFromName(FlightHostWeb.webHostFontLoading, font.__flightFont).then(function(_)
		{
			FlightHostWeb.clearCanvasTextShaperBackendCache(FlightHostWeb.webHostTextShaper);
			promise.complete(font);
			return null;
		}, function(_)
		{
			// OpenFL returns the named font even when the browser cannot load its face.
			promise.complete(font);
			return null;
		});
		return promise.future;
		#elseif (flight >= "0.6.0" && (hl || cpp))
		if (path == null || path == "") return cast Future.withError("A font family is required");
		final registered = __fontByName.get(path);
		if (registered != null) return Future.withValue(registered);
		final host = __getTextHost();
		if (host == null || !discoverSystemFontWithTextHost(host, path)) return cast Future.withError("Cannot find font family " + path);
		__desktopFontFamilies.set(path.toLowerCase(), true);
		final font = new Font(path);
		font.fontType = FontType.DEVICE;
		return Future.withValue(font);
		#else
		return cast Future.withError("Cannot load font from name");
		#end
	}

	/**
		Registers a font in the global font list.

	**/
	public static function registerFont(font:Dynamic):Void
	{
		var instance:Font = null;

		if (Type.getClass(font) == null)
		{
			instance = cast(Type.createInstance(font, []), Font);
		}
		else
		{
			instance = cast(font, Font);
		}

		if (instance != null)
		{
			/*if (Reflect.hasField (font, "resourceName")) {

				instance.fontName = __ofResource (Reflect.field (font, "resourceName"));

			}*/

			__registeredFonts.push(instance);
			__fontByName[instance.fontName] = instance;
			__registryRevision++;
		}
	}

	#if ((js && flight_esm) || (flight >= "0.6.0" && (hl || cpp)))
	@:allow(openfl.utils.AssetLibrary)
	@:noCompletion private function __registerAssetFont():Void
	{
		// Project assets expose the full face name while shaping uses the loaded family.
		if (__fullName != null) fontName = __fullName;
		registerFont(this);
	}
	#end

	@:allow(openfl.text.TextField)
	private static function __findTextFace(format:TextFormat, embeddedOnly:Bool):{family:String, namedStyle:Bool}
	{
		final name = format.font ?? "_serif";
		final family = StringTools.replace(StringTools.replace(name, " Normal", ""), " Regular", "");
		final variants:Array<String> = [];
		if (format.bold && format.italic) variants.push(family + " Bold Italic");
		if (format.bold) variants.push(family + " Bold");
		if (format.italic) variants.push(family + " Italic");
		for (variant in variants)
		{
			if (!__fontByName.exists(variant)) continue;
			final face = __findNamedTextFace(variant, embeddedOnly);
			if (face != null) return {family: face.__loadedFamily ?? face.fontName, namedStyle: true};
		}

		final exact = __findNamedTextFace(name, embeddedOnly);
		if (exact != null)
			return {family: exact.__loadedFamily ?? exact.fontName, namedStyle: false};

		#if (flight >= "0.6.0" && (hl || cpp))
		for (face in __registeredFonts)
		{
			if (face == null) continue;
			final path = face.__loadedPath #if lime ?? face.__fontPath #end;
			if (path != null && (path == name || haxe.io.Path.withoutDirectory(path) == name) && __canUseTextFace(face, embeddedOnly))
				return {family: face.__loadedFamily ?? face.fontName, namedStyle: false};
		}
		#end
		return null;
	}

	@:noCompletion private static function __findNamedTextFace(name:String, embeddedOnly:Bool):Font
	{
		#if (hl || cpp)
		for (face in __registeredFonts)
		{
			if (face != null && face.fontName == name && __canUseTextFace(face, embeddedOnly)) return face;
		}
		return null;
		#else
		final face = __fontByName.get(name);
		return __canUseTextFace(face, embeddedOnly) ? face : null;
		#end
	}

	@:noCompletion private static function __canUseTextFace(face:Font, embeddedOnly:Bool):Bool
	{
		if (face == null) return false;
		if (face.fontType != FontType.EMBEDDED) return !embeddedOnly;
		#if (js && flight_esm)
		return face.__flightFont.face != null;
		#else
		return true;
		#end
	}

	#if ((js && flight_esm) || (flight >= "0.6.0" && (hl || cpp)))
	@:noCompletion private static function __createEmbeddedFont(bytes:ByteArray):Font
	{
		final data:Bytes = bytes;
		final names = FontFamily.read(data, bytes.length);
		var family = names?.family;
		if (family == null) family = EmbeddedFonts.generatedName(data, bytes.length);
		final font = new Font(family);
		font.__loadedFamily = family;
		font.__fullName = names?.fullName;
		font.fontType = FontType.EMBEDDED;
		return font;
	}
	#end

	#if (flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private static var __systemDefaultFamilies:Map<String, Null<String>> = new Map();

	/** The family fontconfig chooses for `serif`, `sans` or `mono`, as OpenFL 9.5.2's TextEngine asks `fc-match` on Linux. **/
	@:noCompletion private static function __systemDefaultFamily(generic:String):Null<String>
	{
		if (__systemDefaultFamilies.exists(generic)) return __systemDefaultFamilies.get(generic);
		var family:Null<String> = null;
		// HashLink builds do not define linux, so the platform is checked when the program runs.
		if (Sys.systemName() == "Linux") try
		{
			final process = new sys.io.Process("fc-match", [generic, "-f%{family}"]);
			final output = StringTools.trim(process.stdout.readAll().toString());
			if (process.exitCode() == 0 && output != "") family = output.split(",")[0];
			process.close();
		}
		catch (_:Dynamic) {}
		__systemDefaultFamilies.set(generic, family);
		return family;
	}

	@:noCompletion private static function __getTextHost():TextHost
	{
		return EmbeddedFonts.host();
	}

	@:noCompletion private static function __loadDesktopFamily(family:String):Bool
	{
		final key = family.toLowerCase();
		if (__desktopFontFamilies.exists(key)) return __desktopFontFamilies.get(key);
		final host = __getTextHost();
		final loaded = host != null && discoverSystemFontWithTextHost(host, family);
		__desktopFontFamilies.set(key, loaded);
		return loaded;
	}

	// What __desktopTextFamily chose for each family and style. Its answer depends only on the families found, which
	// __desktopFontFamilies keeps for the run, and text fields ask on every format change
	@:noCompletion private static var __desktopTextFamilies:Map<String, String> = new Map();

	@:allow(openfl.text.TextField)
	@:noCompletion private static function __desktopTextFamily(family:String, bold:Bool, italic:Bool):String
	{
		final key = (bold ? "b" : "-") + (italic ? "i" : "-") + family;
		final known = __desktopTextFamilies.get(key);
		if (known != null) return known;
		final chosen = __chooseDesktopTextFamily(family, bold, italic);
		__desktopTextFamilies.set(key, chosen);
		return chosen;
	}

	@:noCompletion private static function __chooseDesktopTextFamily(family:String, bold:Bool, italic:Bool):String
	{
		// Only the device font names pick their own class. Any other family that is not registered, embedded or
		// installed falls back to the _serif set, as in OpenFL 9.5.2's TextEngine and Flash's missing device fonts.
		final generic = switch (family.toLowerCase())
		{
			case "_sans", "sans", "sans-serif": "sans";
			case "_typewriter", "monospace", "mono": "mono";
			default: "serif";
		};
		final fallback = switch (generic)
		{
			case "serif": ["Times New Roman", "Liberation Serif", "DejaVu Serif"];
			case "mono": ["Courier New", "Liberation Mono", "DejaVu Sans Mono"];
			default: ["Arial", "Liberation Sans", "DejaVu Sans"];
		};
		// OpenFL 9.5.2 on Linux (TextEngine) takes its default fonts from fontconfig's serif, sans and mono choices,
		// so a family the system does not have falls back to that face before the fixed list.
		final system = __systemDefaultFamily(generic);
		if (system != null) fallback.unshift(system);
		for (name in [family].concat(fallback))
		{
			final stem = StringTools.replace(name, " Regular", "");
			if (bold && italic && __loadDesktopFamily(stem + " Bold Italic")) return stem + " Bold Italic";
			if (bold && __loadDesktopFamily(stem + " Bold")) return stem + " Bold";
			if (italic && __loadDesktopFamily(stem + " Italic")) return stem + " Italic";
			if (__loadDesktopFamily(name)) return name;
		}
		return family;
	}
	#end

	#if lime
	@:noCompletion private function __fromLimeFont(font:LimeFont):Void
	{
		__copyFrom(font);
		if (font == null) return;
		// The Lime font registered its face with Flight under its name, which shaping finds it by
		fontType = FontType.EMBEDDED;
		__loadedFamily = font.name;
		__fullName = font.name;
		#if (flight >= "0.6.0" && (hl || cpp))
		__fontName = font.name;
		__loadedPath = @:privateAccess font.__fontPath;
		if (font.name != null) __desktopFontFamilies.set(font.name.toLowerCase(), true);
		#else
		if (__flightFont == null)
			__flightFont = FlightFont.createFontResource(font.name);
		else
			__flightFont.family = font.name;
		#if (js && flight_esm)
		// The face the Lime font registered, which the browser renderer draws with
		if (font.src != null) __flightFont.face = font.src;
		#end
		#end
	}
	#end

	@:noCompletion private function __initialize():Bool
	{
		#if (lime && native)
		if (!__initialized)
		{
			if (src != null)
			{
				// TODO: How does src get defined without being initialized in Lime?
				// lime-flight reads a face's metrics as it loads it, so a font with a source has them already
				__initialized = true;
			}
			else if (src == null && __fontID != null)
			{
				var assets:Dynamic = Type.resolveClass("openfl.utils.Assets");
				if (assets != null && Reflect.callMethod(assets, Reflect.field(assets, "isLocal"), [__fontID]))
				{
					__fromBytes(Reflect.callMethod(assets, Reflect.field(assets, "getBytes"), [__fontID]));
					__initialized = true;
				}
			}
		}
		#end

		return __initialized;
	}

	// Get & Set Methods
	@:noCompletion private inline function get_fontName():String
	{
		#if lime
		return name;
		#elseif (flight >= "0.6.0" && (hl || cpp))
		return __fontName;
		#else
		return __flightFont.family;
		#end
	}

	@:noCompletion private inline function set_fontName(value:String):String
	{
		#if (flight >= "0.6.0" && (hl || cpp))
		#if lime
		name = value;
		#end
		return __fontName = value;
		#else
		__flightFont.family = value;
		#if lime
		return name = value;
		#else
		return value;
		#end
		#end
	}
}
#if npm_esm_font
// Linked to the shared ESM ByteArray runtime by the npm builder.
@:native("$openflFontByteArray")
private extern class NpmFontByteArray
{
	static function loadFromFile(path:String):Future<ByteArray>;
}
#end
#else
typedef Font = flash.text.Font;
#end
