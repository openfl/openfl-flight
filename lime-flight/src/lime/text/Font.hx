package lime.text;

import flighthost.EmbeddedFonts;
import flighthost.FontCmap;
import flighthost.FontFamily;
import haxe.io.Bytes;
import lime.app.Future;
import lime.app.Promise;
import lime.utils.Bytes as LimeBytes;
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
	#if sys
	private var cmap:FontCmap;
	#end

	public function new(name:String = null)
	{
		this.name = name;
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
		#if (js && html5)
		final font = new Font();
		#else
		final font = fromBytes(LimeBytes.fromFile(path));
		#end
		if (font != null) font.__fontPath = path;
		return font;
	}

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
			src = bytes;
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

	@:noCompletion private function __loadFromName(name:String):Future<Font>
	{
		#if (js && flight_esm)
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
}
