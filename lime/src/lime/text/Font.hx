package lime.text;

import lime._internal.flight.EmbeddedFonts;
import lime._internal.flight.FontCmap;
import lime._internal.flight.FontFamily;
import haxe.io.Bytes;
import lime.app.Future;
import lime.app.Promise;
import lime.graphics.Image;
import lime.math.Vector2;
import lime.utils.Bytes as LimeBytes;
#if (hl || cpp)
import lime._internal.flight.CairoImageContext.NativeFreeTypeFont;
import lime._internal.flight.CairoImageContext.NativeSystemFonts;
import haxe.io.BytesInput;
import lime.graphics.ImageBuffer;
import lime.utils.UInt8Array;
#end
#if (js && flight_esm)
import flight.esm.Font as FlightFont;
import flight.esm.HostWeb;
#end

#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
#if (!display && !flash && !nodejs && !macro)
@:autoBuild(lime._internal.macros.FontMacro.embed())
#end
class Font
{
	public var ascender:Int = 0;
	public var descender:Int = 0;
	public var height:Int = 0;
	public var name(default, null):String;
	public var numGlyphs:Int = 0;
	public var src:Dynamic;
	public var underlinePosition:Int = 0;
	public var underlineThickness:Int = 0;
	public var strikethroughPosition:Int = 0;
	public var strikethroughThickness:Int = 0;
	public var unitsPerEM:Int = 0;

	#if (lime >= "8.4.0")
	/**
	 * Whether the font style is bold.
	 */
	public var isBold:Bool = false;

	/**
	 * Whether the font style is italic.
	 */
	public var isItalic:Bool = false;

	/**
		May be used enable stem darkening when rendering this font. Stem
		darkening is designed to increase legibility of a font. If a font's stem
		is measured to be narrower than the specified minimum threshold, it will
		be "darkened" by making it a bit bolder.

		This property enables affects the font rendering engine on native
		targets only. On other targets, enabling stem darkening has no effect.

		@see `Font.stemDarkeningParameters`
	**/
	public var stemDarkening(default, set):Bool = false;

	private function set_stemDarkening(enable:Bool):Bool
	{
		if (stemDarkening == enable) return stemDarkening;
		stemDarkening = enable;
		#if (hl || cpp)
		// A font with no data yet takes the setting when it loads
		nativeFace()?.setStemDarkening(enable);
		#end
		return stemDarkening;
	}

	/**
		Configure the stem darkening parameters, which is an array of exactly
		eight integers, consisting of four pairs of x and y values. The x value
		is the stem width, and the y value is the darkening amount. The units of
		each value is 1/1000th of a pixel (so 0.5 pixel would be passed as a
		value of `500`).

		All values must be positive. Each stem width (x) value must be larger
		than the previous stem width value. Each darkening amount (y) value must
		be smaller than the previous darkening amount value.

		For complete details, see the
		[FreeType darkening-parameters documentation](https://freetype.org/freetype2/docs/reference/ft2-properties.html#darkening-parameters).

		@see `Font.stemDarkening`
	**/
	public var stemDarkeningParameters(default, set):Array<Int>;

	private function set_stemDarkeningParameters(params:Array<Int>):Array<Int>
	{
		if (params == null || params.length != 8)
		{
			throw "Darkening parameters length must be exactly 8";
		}
		if (stemDarkeningParameters == params)
		{
			return stemDarkeningParameters;
		}
		stemDarkeningParameters = params;
		__setStemDarkeningParameters();
		return stemDarkeningParameters;
	}

	@:noCompletion private function __setStemDarkeningParameters():Void
	{
		#if (hl || cpp)
		if (stemDarkeningParameters != null) nativeFace()?.setStemDarkeningParameters(stemDarkeningParameters);
		#end
	}

	/** Sets an OpenType variable-font axis. Unsupported axes/fonts return false.
	 * Clone/reload a font before changing an axis when other renderers share its source.
	 */
	public function setVariation(tag:String, coordinate:Float):Bool
	{
		if (tag == null || tag.length != 4 || !Math.isFinite(coordinate)) return false;
		for (i in 0...4) if (tag.charCodeAt(i) < 32 || tag.charCodeAt(i) > 126) return false;
		#if (hl || cpp)
		final face = nativeFace();
		if (face == null) return false;
		final changed = face.setVariation((tag.charCodeAt(0) << 24) | (tag.charCodeAt(1) << 16) | (tag.charCodeAt(2) << 8) | tag.charCodeAt(3),
			coordinate);
		if (changed) readStyle(face);
		return changed;
		#else
		return false;
		#end
	}
	#end

	@:noCompletion private var __fontPath:String;
	// The font file's name, as Lime keeps it beside the path; stock OpenFL finds a registered font by either
	@:noCompletion private var __fontPathWithoutDirectory(get, never):String;
	// The asset a font is read from when first used, as Lime's ManifestResources gives it to stock OpenFL's fonts
	@:noCompletion private var __fontID:String;

	private function get___fontPathWithoutDirectory():String
	{
		return __fontPath == null ? null : haxe.io.Path.withoutDirectory(__fontPath);
	}
	@:noCompletion private var __fontFaceIndex:Int = 0;
	#if sys
	private var cmap:FontCmap;
	#end

	public function new(name:String = null)
	{
		this.name = name;
	}

	/**
	 * Decomposes the font into outline data, with the glyph outlines auto-hinted.
	 *
	 * @return An instance of `NativeFontData` that contains decomposed font outline information.
	 */
	public function decompose():NativeFontData
	{
		return __decompose(true);
	}

	#if (lime >= "8.4.0")
	/**
	 * Decomposes the font into outline data, keeping the glyph outlines unhinted, as
	 * the font draws them.
	 *
	 * @return An instance of `NativeFontData` that contains decomposed font outline information.
	 */
	public function decomposeUnhinted():NativeFontData
	{
		return __decompose(false);
	}
	#end

	@:noCompletion private function __decompose(forceAutoHint:Bool):NativeFontData
	{
		#if (hl || cpp)
		final face = nativeFace();
		if (face == null) throw "Uninitialized font handle.";
		final bytes = face.bytes;
		// The face is left at the 320 points at 72 DPI the outlines are read at, as Lime leaves it
		final outline = face.decompose(forceAutoHint);
		if (outline == null) return null;
		final input = new BytesInput(outline);
		final flags = input.readInt32();
		final style = input.readInt32();
		final em = input.readInt32();
		final metrics = readOutlineMetrics(bytes, __fontFaceIndex, input);
		final family = readOutlineString(input);
		// Null for a font with no style name (#2596)
		final styleName = readOutlineString(input);
		// Built untyped, as on HashLink the arrays are native ones, as Lime's binding gives them
		final glyphs:Array<Dynamic> = [];
		for (_ in 0...input.readInt32())
		{
			final glyph:Dynamic = {
				char_code: input.readInt32(), advance: input.readInt32(), min_x: input.readInt32(),
				max_x: input.readInt32(), min_y: input.readInt32(), max_y: input.readInt32()
			};
			glyph.points = nativeArray([for (_ in 0...input.readInt32()) input.readInt32()]);
			glyphs.push(glyph);
		}
		final hasKerning = (flags & 64) != 0;
		final pairCount = input.readInt32();
		final kerning:Array<Dynamic> = hasKerning ? [for (_ in 0...pairCount)
			{left_glyph: input.readInt32(), right_glyph: input.readInt32(), x: input.readInt32(), y: input.readInt32()}] : null;
		final data:Dynamic = {
			has_kerning: hasKerning, is_fixed_width: (flags & 4) != 0, has_glyph_names: (flags & 512) != 0,
			is_italic: (style & 1) != 0, is_bold: (style & 2) != 0, num_glyphs: glyphs.length,
			family_name: (__fontFaceIndex == 0 ? readNames(bytes) : null)?.fullName ?? family, style_name: styleName, em_size: em,
			ascend: metrics.ascend, descend: metrics.descend, height: metrics.height
		};
		data.glyphs = nativeArray(glyphs);
		data.kerning = kerning == null ? null : nativeArray(kerning);
		return data;
		#else
		return null;
		#end
	}

	#if (hl || cpp)
	private static function readOutlineString(input:BytesInput):String
	{
		final length = input.readInt32();
		return length < 0 ? null : input.readString(length);
	}

	// Lime's HashLink binding gives the decomposed arrays as native arrays, as code written for it reads them
	private static function nativeArray<T>(values:Array<T>):Dynamic
	{
		#if hl
		final native = new hl.NativeArray<T>(values.length);
		for (i in 0...values.length) native[i] = values[i];
		return native;
		#else
		return values;
		#end
	}
	#end

	public static function fromBytes(bytes:Bytes):Font
	{
		if (bytes == null) return null;
		final font = new Font();
		return font.__fromBytes(bytes) ? font : null;
	}

	#if (lime >= "8.4.0")
	/**
	 * Creates a Font instance from a file path.
	 *
	 * @param path The file path of the font.
	 * @param faceIndex Which font of a collection to load, such as a `.ttc` file holds several of, from 0.
	 * @return A `Font` instance.
	 */
	public static function fromFile(path:String, faceIndex:Int = 0):Font
	#else
	public static function fromFile(path:String):Font
	#end
	{
		if (path == null) return null;
		final font = new Font();
		return font.__fromFile(path #if (lime >= "8.4.0"), faceIndex #end) ? font : null;
	}

	@:noCompletion private function __fromFile(path:String, faceIndex:Int = 0):Bool
	{
		#if (js && html5)
		__fontPath = path;
		return true;
		#else
		final bytes = LimeBytes.fromFile(path);
		if (bytes == null || !__fromBytes(bytes, faceIndex)) return false;
		__fontPath = path;
		return true;
		#end
	}

	#if lime_stock_openfl
	@:noCompletion private function __copyFrom(other:Font):Void
	{
		if (other == null) return;
		ascender = other.ascender;
		descender = other.descender;
		height = other.height;
		name = other.name;
		numGlyphs = other.numGlyphs;
		src = other.src;
		underlinePosition = other.underlinePosition;
		underlineThickness = other.underlineThickness;
		strikethroughPosition = other.strikethroughPosition;
		strikethroughThickness = other.strikethroughThickness;
		unitsPerEM = other.unitsPerEM;
		#if (lime >= "8.4.0")
		isBold = other.isBold;
		isItalic = other.isItalic;
		stemDarkening = other.stemDarkening;
		if (other.stemDarkeningParameters != null) stemDarkeningParameters = other.stemDarkeningParameters;
		#end
		__fontPath = other.__fontPath;
		__fontFaceIndex = other.__fontFaceIndex;
		__fontID = other.__fontID;
	}

	// Lime reads a loaded face's names and metrics here; lime-flight reads them as the face is loaded (__fromBytes,
	// __fromFile), so a font with a source has them already
	@:noCompletion private function __initializeSource():Void {}
	#end

	#if (lime >= "8.4.0")
	/**
		Loads the installed font of the system's family `name`, such as `"Arial"`
		or `"Noto Sans"`, found by any of the family's names. `bold` and `italic`
		choose the face of the family closest to them.

		The names `"_sans"`, `"_serif"` and `"_typewriter"`, which are Flash's
		device fonts, give the system's usual font of each kind: Arial, Times New
		Roman and Courier New on Windows, Helvetica, Times and Courier on macOS
		and iOS, and the `sans-serif`, `serif` and `monospace` families on Linux
		and Android.

		Native targets ask the system: DirectWrite on Windows, Core Text on macOS
		and iOS, fontconfig on Linux, and the font list of Android. Each call loads
		the font again, so an application that asks often should keep it.

		@param name The family name of the font.
		@param bold Whether to choose the family's bold face.
		@param italic Whether to choose the family's italic face.
		@return A `Font` instance, or `null` where no installed family has the
		name, and on HTML5 and Flash, which draw device fonts by name themselves.
	**/
	public static function fromSystem(name:String, bold:Bool = false, italic:Bool = false):Font
	{
		if (name == null || name.length == 0) return null;
		#if (hl || cpp)
		for (family in __getSystemFamilies(name))
		{
			final font = __fromSystemMatch(NativeSystemFonts.find(family, bold, italic));
			if (font != null) return font;
		}
		#end
		return null;
	}

	/**
		Loads an installed font with glyphs for the start of `text`, chosen as
		the system chooses one for text its fonts don't have, such as Chinese or
		Japanese text in a font for Latin text. The font has a glyph for at
		least the first character of `text`, so to draw text in a font that lacks
		some of its characters, find a font for each run of characters it lacks.

		@param text The text, whose first character the font must have.
		@param name The family the text is in, from which the system's choice
		starts, or `null` for the system's default. `"_sans"`, `"_serif"` and
		`"_typewriter"` are as `fromSystem()` takes them.
		@param bold Whether to choose a bold face.
		@param italic Whether to choose an italic face.
		@param language The language of the text, as a BCP 47 tag such as `"ja"`
		or `"zh-Hans"`, which chooses among the fonts for Han characters, as
		Chinese, Japanese and Korean draw them differently, or `null` for the
		user's language.
		@return A `Font` instance, or `null` where no installed font has the first
		character, and on HTML5 and Flash, where the browser or player falls back
		itself.
	**/
	public static function fromSystemFallback(text:String, name:String = null, bold:Bool = false, italic:Bool = false, language:String = null):Font
	{
		if (text == null || text.length == 0) return null;
		#if (hl || cpp)
		final family = name != null && name.length > 0 ? __getSystemFamilies(name)[0] : null;
		return __fromSystemMatch(NativeSystemFonts.fallback(text, family, bold, italic, language));
		#else
		return null;
		#end
	}

	/**
		The family names of the fonts installed on the system, sorted, as Flash's
		`Font.enumerateFonts(true)` lists device fonts. Each one can be given to
		`fromSystem()`.

		@return The names, or an empty array on HTML5 and Flash.
	**/
	public static function getSystemFontNames():Array<String>
	{
		final names:Array<String> = [];
		#if (hl || cpp)
		final list = NativeSystemFonts.names();
		if (list != null)
		{
			for (name in list.split("\n"))
			{
				if (name.length > 0 && names.indexOf(name) == -1) names.push(name);
			}
		}
		#end
		names.sort(function(a, b) return Reflect.compare(a.toLowerCase(), b.toLowerCase()));
		return names;
	}

	// The families to look for, in order, for a name that may be one of Flash's device fonts
	@:noCompletion private static function __getSystemFamilies(name:String):Array<String>
	{
		return switch (name)
		{
			#if windows
			case "_sans": ["Arial", "Segoe UI"];
			case "_serif": ["Times New Roman", "Georgia"];
			case "_typewriter": ["Courier New", "Consolas"];
			#elseif (mac || ios || tvos)
			case "_sans": ["Helvetica", "Arial"];
			case "_serif": ["Times", "Times New Roman"];
			case "_typewriter": ["Courier", "Courier New"];
			#else
			case "_sans": ["sans-serif"];
			case "_serif": ["serif"];
			case "_typewriter": ["monospace"];
			#end
			default: [name];
		}
	}

	#if (hl || cpp)
	// A face as the native lookups give it: its index, 0x1F, then its file's path
	@:noCompletion private static function __fromSystemMatch(match:String):Font
	{
		if (match == null) return null;
		final separator = match.indexOf(String.fromCharCode(0x1F));
		if (separator < 0) return null;
		final index = Std.parseInt(match.substr(0, separator));
		return fromFile(match.substr(separator + 1), index != null ? index : 0);
	}
	#end
	#end

	public static function loadFromBytes(bytes:Bytes):Future<Font>
	{
		return Future.withValue(fromBytes(bytes));
	}

	public static function loadFromFile(path:String):Future<Font>
	{
		return LimeBytes.loadFromFile(path).then(bytes -> {
			final font = fromBytes(bytes);
			if (font == null) return cast Future.withError("");
			font.__fontPath = path;
			return Future.withValue(font);
		});
	}

	public static function loadFromName(path:String):Future<Font>
	{
		return new Font().__loadFromName(path);
	}

	public function getGlyph(character:String):Glyph
	{
		#if sys
		if ((cmap == null #if (hl || cpp) && nativeFace() == null #end) || character == null || character == "") return 0;
		final iterator = new haxe.iterators.StringIteratorUnicode(character);
		return glyphForCodePoint(iterator.next());
		#else
		return -1;
		#end
	}

	public function getGlyphs(characters:String = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!@#$%^`'\"/\\&*()[]{}<>|:;_-+=?,. "):Array<Glyph>
	{
		#if sys
		// A font without data has no glyphs to give (Lime 8.4.0)
		if (characters == null || (cmap == null #if (hl || cpp) && nativeFace() == null #end)) return [];
		final glyphs:Array<Glyph> = [];
		for (code in new haxe.iterators.StringIteratorUnicode(characters))
		{
			if (code == 0) break;
			glyphs.push(glyphForCodePoint(code));
		}
		return glyphs;
		#else
		return null;
		#end
	}

	public function getGlyphMetrics(glyph:Glyph):GlyphMetrics
	{
		#if (hl || cpp)
		// At the size the face was last given, as Lime reads them
		final metrics = nativeFace()?.glyphMetrics(glyph);
		if (metrics != null)
		{
			final result = new GlyphMetrics();
			result.advance = new Vector2(metrics.horizontalAdvance, metrics.verticalAdvance);
			result.height = metrics.height;
			result.horizontalBearing = new Vector2(metrics.horizontalX, metrics.horizontalY);
			result.verticalBearing = new Vector2(metrics.verticalX, metrics.verticalY);
			return result;
		}
		#end
		return null;
	}

	/**
	 * Renders a specific glyph to an image, at 96 DPI. `renderGlyphWithLoadFlags()`
	 * renders at another DPI.
	 *
	 * @param glyph The glyph to render.
	 * @param fontSize The size to render the glyph at.
	 * @return An `Image` instance representing the rendered glyph.
	 */
	public function renderGlyph(glyph:Glyph, fontSize:Int):Image
	{
		return __renderGlyph(glyph, fontSize, 96, null, 0);
	}

	#if (lime >= "8.4.0")
	/**
	 * Renders a specific glyph to an image using explicit FreeType load flags.
	 *
	 * @param glyph The glyph to render.
	 * @param fontSize The size to render the glyph at.
	 * @param dpi The DPI used to size the glyph before rasterization.
	 * @param loadFlags Additional FreeType load flags to apply when rasterizing.
	 * @param subpixelX A horizontal shift of the outline before rasterizing, in pixels (0 to 1): for
	 *   drawing a glyph at a whole pixel while showing where it falls between pixels. The image's
	 *   origin stays at the whole pixel. Without `loadFlags`, a shifted glyph is rendered as
	 *   `renderGlyph()` renders it.
	 * @return An `Image` instance representing the rendered glyph.
	 */
	public function renderGlyphWithLoadFlags(glyph:Glyph, fontSize:Int, dpi:Int = 96, ?loadFlags:Int, subpixelX:Float = 0.0):Image
	{
		return __renderGlyph(glyph, fontSize, dpi, loadFlags, subpixelX);
	}
	#end

	@:noCompletion private function __renderGlyph(glyph:Glyph, fontSize:Int, dpi:Int, loadFlags:Null<Int>, subpixelX:Float):Image
	{
		#if (hl || cpp)
		final face = nativeFace();
		if (face == null || fontSize < 0) return null;
		face.setSize(fontSize, dpi);
		final raster = face.renderGlyph(glyph, loadFlags == null ? -1 : loadFlags, Math.round(subpixelX * 64));
		if (raster != null && raster.width > 0 && raster.height > 0)
		{
			final buffer = new ImageBuffer(new UInt8Array(raster.pixels), raster.width, raster.height, 32);
			final image = new Image(buffer, 0, 0, raster.width, raster.height);
			image.x = raster.x;
			image.y = raster.y;
			return image;
		}
		#end
		return null;
	}

	public function renderGlyphs(glyphs:Array<Glyph>, fontSize:Int):Map<Glyph, Image>
	{
		#if (hl || cpp)
		if (fontSize < 0 || glyphs == null) return null;
		#if (hl && lime < "8.4.0")
		// Lime 8.3's HashLink binding sizes the face and gives no atlas
		nativeFace()?.setSize(fontSize, 96);
		return null;
		#end
		final unique = new Map<Int, Bool>();
		for (glyph in glyphs) unique.set(glyph, true);
		final images = new Map<Int, Image>();
		final entries = [];
		var width = 128;
		var height = 128;
		for (glyph in unique.keys())
		{
			// Rendered as renderGlyph() renders, without calling a subclass's
			final image = __renderGlyph(glyph, fontSize, 96, null, 0);
			if (image == null) continue;
			entries.push({glyph: glyph, image: image, x: 0, y: 0});
			while (image.width > width) width *= 2;
		}
		if (entries.length == 0) return null;

		while (width <= Std.int(0x7fffffff / height))
		{
			var x = 0;
			var y = 0;
			var rowHeight = 0;
			var fits = true;
			for (entry in entries)
			{
				if (x + entry.image.width > width)
				{
					x = 0;
					y += rowHeight + 1;
					rowHeight = 0;
				}
				if (y + entry.image.height > height)
				{
					fits = false;
					break;
				}
				entry.x = x;
				entry.y = y;
				x += entry.image.width + 1;
				if (entry.image.height > rowHeight) rowHeight = entry.image.height;
			}
			if (!fits)
			{
				if (width < height) width *= 2 else height *= 2;
				continue;
			}
			final data = new UInt8Array(width * height);
			final buffer = new ImageBuffer(data, width, height, 8);
			for (entry in entries)
			{
				final image = entry.image;
				for (row in 0...image.height)
				{
					final source = row * image.width * 4 + 3;
					final destination = (row + entry.y) * width + entry.x;
					for (column in 0...image.width) data[destination + column] = image.buffer.data[source + column * 4];
				}
				final glyphImage = new Image(buffer, entry.x, entry.y, image.width, image.height);
				glyphImage.x = image.x;
				glyphImage.y = image.y;
				images.set(entry.glyph, glyphImage);
			}
			return cast images;
		}
		#end
		return null;
	}

	@:noCompletion private function __fromBytes(bytes:Bytes, faceIndex:Int = 0):Bool
	{
		if (bytes == null || bytes.length == 0) return false;
		try
		{
			#if (hl || cpp)
			// FreeType reads the font, as Lime's native fonts are read, so fonts that aren't SFNT, such as BDF, open too
			final face = NativeFreeTypeFont.open(bytes, faceIndex);
			if (face == null) return false;
			final names = faceIndex == 0 ? readNames(bytes) : null;
			final family = name ?? names?.fullName ?? names?.family ?? face.familyName() ?? EmbeddedFonts.generatedName(bytes, bytes.length);
			#if (flight >= "0.6.0")
			// Flight draws the SFNT fonts it registers; Lime's own rendering needs only the FreeType face
			if (names != null) EmbeddedFonts.register(bytes, family);
			#end
			src = face;
			__fontFaceIndex = faceIndex;
			readFaceMetrics(face);
			if (names != null)
			{
				readMetrics(bytes);
				cmap = FontCmap.read(bytes);
			}
			else cmap = null;
			#if (lime >= "8.4.0")
			readStyle(face);
			if (stemDarkening) face.setStemDarkening(true);
			__setStemDarkeningParameters();
			#end
			name = family;
			return true;
			#else
			final names = FontFamily.read(bytes, bytes.length);
			final family = name ?? #if sys names?.fullName ?? #end names?.family ?? EmbeddedFonts.generatedName(bytes, bytes.length);
			#if (js && flight_esm)
			final face = EmbeddedFonts.register(bytes, family);
			if (face == null) return false;
			src = face;
			#end
			#if sys
			readMetrics(bytes);
			cmap = FontCmap.read(bytes);
			#end
			name = family;
			return true;
			#end
		}
		catch (_:haxe.Exception)
		{
			return false;
		}
	}

	#if (hl || cpp)
	private inline function nativeFace():NativeFreeTypeFont
	{
		return Std.downcast(src, NativeFreeTypeFont);
	}

	// The SFNT naming table's names, or null for a font that isn't SFNT
	private static function readNames(bytes:Bytes):{family:String, fullName:String}
	{
		try
		{
			return FontFamily.read(bytes, bytes.length);
		}
		catch (_:Dynamic)
		{
			return null;
		}
	}

	// The metrics FreeType reads for any font, which an SFNT font's own tables then give as Lime's tools write them
	private function readFaceMetrics(face:NativeFreeTypeFont):Void
	{
		final info = face.info();
		if (info == null) return;
		numGlyphs = info[2];
		unitsPerEM = info[3];
		ascender = info[4];
		descender = info[5];
		height = info[6];
		underlinePosition = info[7];
		underlineThickness = info[8];
	}

	#if (lime >= "8.4.0")
	private function readStyle(face:NativeFreeTypeFont):Void
	{
		final style = face.styleFlags();
		isItalic = (style & 1) != 0;
		isBold = (style & 2) != 0;
	}
	#end

	@:noCompletion private function __setSize(size:Int, dpi:Int = 72):Void
	{
		nativeFace()?.setSize(size, dpi);
	}
	#end

	#if sys
	private function glyphForCodePoint(code:Int):Glyph
	{
		#if (hl || cpp)
		if (cmap == null)
		{
			final face = nativeFace();
			return face == null ? 0 : face.glyphIndex(code);
		}
		#end
		final glyph = cmap == null ? 0 : cmap.glyph(code);
		return glyph >= 0 && glyph < numGlyphs ? glyph : 0;
	}
	#end

	// The font's own metrics, as Lime reads them natively and its HTML5 tools write them for an embedded font.
	#if (sys || (js && flight_esm))
	private function readMetrics(bytes:Bytes):Void
	{
		final header = FontFamily.table(bytes, bytes.length, "head");
		if (header != null && header.length >= 20) unitsPerEM = readUnsigned16(bytes, header.offset + 18);
		final horizontal = FontFamily.table(bytes, bytes.length, "hhea");
		if (horizontal != null && horizontal.length >= 10)
		{
			ascender = readSigned16(bytes, horizontal.offset + 4);
			descender = readSigned16(bytes, horizontal.offset + 6);
			height = ascender - descender + readSigned16(bytes, horizontal.offset + 8);
		}
		final maximum = FontFamily.table(bytes, bytes.length, "maxp");
		if (maximum != null && maximum.length >= 6) numGlyphs = readUnsigned16(bytes, maximum.offset + 4);
		final post = FontFamily.table(bytes, bytes.length, "post");
		if (post != null && post.length >= 12)
		{
			underlineThickness = readSigned16(bytes, post.offset + 10);
			underlinePosition = readSigned16(bytes, post.offset + 8) - (underlineThickness >> 1);
		}
		final os2 = FontFamily.table(bytes, bytes.length, "OS/2");
		if (os2 == null || os2.length < 30 || readUnsigned16(bytes, os2.offset) == 0xffff) return;
		strikethroughThickness = readSigned16(bytes, os2.offset + 26);
		strikethroughPosition = readSigned16(bytes, os2.offset + 28);
		if (os2.length >= 74 && (readUnsigned16(bytes, os2.offset + 62) & 128) != 0)
		{
			ascender = readSigned16(bytes, os2.offset + 68);
			descender = readSigned16(bytes, os2.offset + 70);
			height = ascender - descender + readSigned16(bytes, os2.offset + 72);
		}
	}

	private static inline function readUnsigned16(bytes:Bytes, offset:Int):Int
	{
		return (bytes.get(offset) << 8) | bytes.get(offset + 1);
	}

	private static inline function readSigned16(bytes:Bytes, offset:Int):Int
	{
		return (readUnsigned16(bytes, offset) << 16) >> 16;
	}
	#end

	#if sys
	#if (hl || cpp)
	private static function readOutlineMetrics(bytes:Bytes, faceIndex:Int, input:BytesInput):{ascend:Int, descend:Int, height:Int}
	{
		final fallback = {ascend: input.readInt32(), descend: input.readInt32(), height: input.readInt32()};
		if (readNames(bytes) == null) return fallback;
		final horizontal = FontFamily.table(bytes, bytes.length, "hhea", faceIndex);
		if (horizontal != null && horizontal.length >= 10)
		{
			final ascend = readSigned16(bytes, horizontal.offset + 4);
			final descend = readSigned16(bytes, horizontal.offset + 6);
			if (ascend != 0 || descend != 0)
				return ascend != 0 && descend != 0 ? {ascend: ascend, descend: descend, height: ascend - descend + readSigned16(bytes, horizontal.offset + 8)} : fallback;
		}
		final os2 = FontFamily.table(bytes, bytes.length, "OS/2", faceIndex);
		if (os2 == null || os2.length < 78 || readUnsigned16(bytes, os2.offset) == 0xffff) return fallback;
		var ascend = readSigned16(bytes, os2.offset + 68);
		var descend = readSigned16(bytes, os2.offset + 70);
		var lineGap = readSigned16(bytes, os2.offset + 72);
		if (ascend == 0 && descend == 0)
		{
			ascend = readSigned16(bytes, os2.offset + 74);
			descend = -readSigned16(bytes, os2.offset + 76);
			lineGap = 0;
		}
		return ascend != 0 && descend != 0 ? {ascend: ascend, descend: descend, height: ascend - descend + lineGap} : fallback;
	}
	#end
	#end

	@:noCompletion private function __loadFromName(name:String):Future<Font>
	{
		#if (js && flight_esm)
		if (__isFontFile(name)) return __loadFromFileName(name);
		this.name = name;
		final promise = new Promise<Font>();
		final resource = FlightFont.createFontResource(name);
		FlightFont.loadFontResourceFromName(HostWeb.webHostFontLoading, resource).then(_ -> {
			HostWeb.clearCanvasTextShaperBackendCache(HostWeb.webHostTextShaper);
			promise.complete(this);
			return null;
		}, _ -> {
			promise.complete(this);
			return null;
		});
		return promise.future;
		#else
		return cast Future.withError("");
		#end
	}

	#if (js && flight_esm)
	// Lime's HTML5 tools declare each embedded font with @font-face under its full name, and load it by
	// that name. Flight builds list the font file itself, so a name that is a font file is fetched and
	// registered under the full name its name table gives, the name Lime's tools would have declared.
	@:noCompletion private static function __isFontFile(name:String):Bool
	{
		if (name == null) return false;
		// Lime adds a cache-breaking query to asset paths.
		var lower = name.toLowerCase();
		for (separator in ["?", "#"])
		{
			final index = lower.indexOf(separator);
			if (index >= 0) lower = lower.substr(0, index);
		}
		for (extension in [".ttf", ".otf", ".ttc", ".woff", ".woff2"])
			if (StringTools.endsWith(lower, extension)) return true;
		return false;
	}

	@:noCompletion private function __loadFromFileName(path:String):Future<Font>
	{
		final promise = new Promise<Font>();
		js.Browser.window.fetch(path).then(response -> response.ok ? response.arrayBuffer() : null).then(buffer -> {
			// Lime completes a web font load that fails too, and text falls back to the browser's font.
			final bytes = buffer == null ? null : Bytes.ofData(buffer);
			// Lime's tools name an embedded font by its full name, as Lime's native fonts are named.
			final names = bytes == null ? null : FontFamily.read(bytes, bytes.length);
			name = names?.fullName ?? names?.family;
			if (bytes == null || !__fromBytes(bytes)) name = path;
			else readMetrics(bytes);
			promise.complete(this);
			return null;
		}).catchError(_ -> {
			name = path;
			promise.complete(this);
			return null;
		});
		return promise.future;
	}
	#end
}

typedef NativeFontData =
{
	var has_kerning:Bool;
	var is_fixed_width:Bool;
	var has_glyph_names:Bool;
	var is_italic:Bool;
	var is_bold:Bool;
	var num_glyphs:Int;
	var family_name:String;
	var style_name:String;
	var em_size:Int;
	var ascend:Int;
	var descend:Int;
	var height:Int;
	var glyphs:Array<NativeGlyphData>;
	var kerning:Array<NativeKerningData>;
}

typedef NativeGlyphData =
{
	var char_code:Int;
	var advance:Int;
	var min_x:Int;
	var max_x:Int;
	var min_y:Int;
	var max_y:Int;
	var points:Array<Int>;
}

typedef NativeKerningData =
{
	var left_glyph:Int;
	var right_glyph:Int;
	var x:Int;
	var y:Int;
}
