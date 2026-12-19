package lime.text;

import flighthost.EmbeddedFonts;
import flighthost.FontCmap;
import flighthost.FontFamily;
import haxe.io.Bytes;
import lime.app.Future;
import lime.app.Promise;
import lime.graphics.Image;
import lime.math.Vector2;
import lime.utils.Bytes as LimeBytes;
#if (hl || cpp)
import flighthost.CairoImageContext.NativeCairoFontFace;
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

	@:noCompletion private var __fontPath:String;
	#if (hl || cpp)
	private var rasterSize = -1;
	#end
	#if sys
	private var cmap:FontCmap;
	#end

	public function new(name:String = null)
	{
		this.name = name;
	}

	public function decompose():NativeFontData
	{
		#if (hl || cpp)
		final bytes = Std.downcast(src, Bytes);
		if (bytes == null) throw "Uninitialized font handle.";
		final outline = NativeCairoFontFace.decompose(bytes);
		if (outline == null) return null;
		// Outline operations use 320 points at 72 DPI, equivalent to 240 points at 96 DPI.
		rasterSize = 240;
		final input = new BytesInput(outline);
		final flags = input.readInt32();
		final style = input.readInt32();
		final em = input.readInt32();
		final metrics = readOutlineMetrics(bytes, input);
		final family = input.readString(input.readInt32());
		final styleName = input.readString(input.readInt32());
		final glyphs:Array<NativeGlyphData> = [];
		for (_ in 0...input.readInt32())
		{
			glyphs.push({
				char_code: input.readInt32(), advance: input.readInt32(), min_x: input.readInt32(),
				max_x: input.readInt32(), min_y: input.readInt32(), max_y: input.readInt32(),
				points: [for (_ in 0...input.readInt32()) input.readInt32()]
			});
		}
		final hasKerning = (flags & 64) != 0;
		final pairCount = input.readInt32();
		final kerning:Array<NativeKerningData> = hasKerning ? [for (_ in 0...pairCount)
			{left_glyph: input.readInt32(), right_glyph: input.readInt32(), x: input.readInt32(), y: input.readInt32()}] : null;
		return {
			has_kerning: hasKerning, is_fixed_width: (flags & 4) != 0, has_glyph_names: (flags & 512) != 0,
			is_italic: (style & 1) != 0, is_bold: (style & 2) != 0, num_glyphs: glyphs.length,
			family_name: FontFamily.read(bytes, bytes.length)?.fullName ?? family, style_name: styleName, em_size: em,
			ascend: metrics.ascend, descend: metrics.descend, height: metrics.height, glyphs: glyphs, kerning: kerning
		};
		#else
		return null;
		#end
	}

	public static function fromBytes(bytes:Bytes):Font
	{
		if (bytes == null) return null;
		final font = new Font();
		return font.__fromBytes(bytes) ? font : null;
	}

	public static function fromFile(path:String):Font
	{
		if (path == null) return null;
		final font = new Font();
		return font.__fromFile(path) ? font : null;
	}

	@:noCompletion private function __fromFile(path:String):Bool
	{
		#if (js && html5)
		__fontPath = path;
		return true;
		#else
		final bytes = LimeBytes.fromFile(path);
		if (bytes == null || !__fromBytes(bytes)) return false;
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
		__fontPath = other.__fontPath;
	}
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
		if (cmap == null || character == null || character == "") return 0;
		final iterator = new haxe.iterators.StringIteratorUnicode(character);
		return glyphForCodePoint(iterator.next());
		#else
		return -1;
		#end
	}

	public function getGlyphs(characters:String = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!@#$%^`'\"/\\&*()[]{}<>|:;_-+=?,. "):Array<Glyph>
	{
		#if sys
		if (characters == null) return [];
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
		final metrics = NativeCairoFontFace.readGlyphMetrics(Std.downcast(src, Bytes), glyph, rasterSize);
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

	public function renderGlyph(glyph:Glyph, fontSize:Int):Image
	{
		#if (hl || cpp)
		if (fontSize < 0) return null;
		rasterSize = fontSize;
		final raster = NativeCairoFontFace.renderGlyph(Std.downcast(src, Bytes), glyph, fontSize);
		if (raster != null)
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
		if (fontSize < 0) return null;
		rasterSize = fontSize;
		#end
		#if cpp
		final unique = new Map<Int, Bool>();
		for (glyph in glyphs) unique.set(glyph, true);
		final images = new Map<Int, Image>();
		final entries = [];
		var width = 128;
		var height = 128;
		for (glyph in unique.keys())
		{
			final image = renderGlyph(glyph, fontSize);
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

	@:noCompletion private function __fromBytes(bytes:Bytes):Bool
	{
		if (bytes.length == 0) return false;
		try
		{
			final names = FontFamily.read(bytes, bytes.length);
			final family = name ?? #if sys names?.fullName ?? #end names?.family ?? EmbeddedFonts.generatedName(bytes, bytes.length);
			#if (js && flight_esm)
			final face = EmbeddedFonts.register(bytes, family);
			if (face == null) return false;
			src = face;
			#elseif (flight >= "0.6.0" && (hl || cpp))
			if (!EmbeddedFonts.register(bytes, family)) return false;
			#end
			#if (hl || cpp)
			src = bytes;
			rasterSize = -1;
			#end
			#if sys
			readMetrics(bytes);
			cmap = FontCmap.read(bytes);
			#end
			name = family;
			return true;
		}
		catch (_:haxe.Exception)
		{
			return false;
		}
	}

	#if sys
	private function glyphForCodePoint(code:Int):Glyph
	{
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
	private static function readOutlineMetrics(bytes:Bytes, input:BytesInput):{ascend:Int, descend:Int, height:Int}
	{
		final fallback = {ascend: input.readInt32(), descend: input.readInt32(), height: input.readInt32()};
		final horizontal = FontFamily.table(bytes, bytes.length, "hhea");
		if (horizontal != null && horizontal.length >= 10)
		{
			final ascend = readSigned16(bytes, horizontal.offset + 4);
			final descend = readSigned16(bytes, horizontal.offset + 6);
			if (ascend != 0 || descend != 0)
				return ascend != 0 && descend != 0 ? {ascend: ascend, descend: descend, height: ascend - descend + readSigned16(bytes, horizontal.offset + 8)} : fallback;
		}
		final os2 = FontFamily.table(bytes, bytes.length, "OS/2");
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
