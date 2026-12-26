package lime.text.harfbuzz;

#if (!lime_doc_gen || lime_harfbuzz)
import lime.math.Vector2;
import lime.system.CFFIPointer;
#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
import lime._internal.flight.CairoImageContext.NativeHarfBuzzFont;
import lime.system.CFFIPointer.ManagedHandle;
#end

abstract HBFont(CFFIPointer) from CFFIPointer to CFFIPointer
{
	public static var empty(get, never):HBFont;

	public var face(get, never):HBFace;
	public var immutable(get, never):Bool;
	public var parent(get, never):HBFont;
	public var ppem(get, set):Vector2;
	public var scale(get, set):Vector2;

	public function new(face:HBFace)
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		final data = face.forFont();
		this = new CFFIPointer(new HarfBuzzFontState(face, empty, new NativeHarfBuzzFont(data.bytes, data.index, data.upem, data.glyphs)));
		#else
		this = null;
		#end
	}

	public function addGlyphOriginForDirection(glyph:Int, direction:HBDirection, x:Int, y:Int):Void
	{
		// The Lime signature passes the coordinates by value.
	}

	public function createSubFont():HBFont
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		final state = state();
		final source:HBFont = this;
		return state == null ? cast null : new CFFIPointer(new HarfBuzzFontState(state.face, source, state.native.subFont()));
		#else
		return null;
		#end
	}

	public function getGlyphAdvanceForDirection(glyph:Int, direction:HBDirection):Vector2
	{
		return #if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro) vector(0, glyph, 0, direction) #else null #end;
	}

	public function getGlyphKerningForDirection(glyph:Int, firstGlyph:Int, secondGlyph:Int, direction:HBDirection):Vector2
	{
		return #if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro) vector(1, firstGlyph, secondGlyph, direction) #else null #end;
	}

	public function getGlyphOriginForDirection(glyph:Int, direction:HBDirection):Vector2
	{
		return #if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro) vector(2, glyph, 0, direction) #else null #end;
	}

	public function glyphFromString(s:String):Int
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		final glyph = nativeFont()?.glyphFromString(s) ?? -1;
		// Lime 8.4 gives -1 where HarfBuzz reads no glyph, where 8.3 gave 0
		return #if (lime >= "8.4.0-rc.1") glyph #else glyph < 0 ? 0 : glyph #end;
		#else
		return 0;
		#end
	}

	public function glyphToString(codepoint:Int):String
	{
		return #if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro) nativeFont()?.glyphToString(codepoint) #else null #end;
	}

	public function makeImmutable():Void
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro) nativeFont()?.freeze(); #end
	}

	public function subtractGlyphOriginForDirection(glyph:Int, direction:HBDirection, x:Int, y:Int):Void
	{
		// The Lime signature passes the coordinates by value.
	}

	private static function get_empty():HBFont
	{
		return #if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro) HarfBuzzFontState.EMPTY #else null #end;
	}

	@:noCompletion private function get_face():HBFace
	{
		return #if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro) state()?.face #else null #end;
	}

	@:noCompletion private function get_immutable():Bool
	{
		return #if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro) nativeFont()?.isImmutable() ?? false #else false #end;
	}

	@:noCompletion private function get_parent():HBFont
	{
		return #if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro) state()?.parent #else null #end;
	}

	@:noCompletion private inline function get_ppem():Vector2
	{
		#if (lime >= "8.4.0-rc.1")
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		final value = nativeFont()?.ppem();
		return value == null ? null : new Vector2(value.x, value.y);
		#else
		return null;
		#end
		#else
		// Lime 8.3's binding reads scale for both getters.
		return get_scale();
		#end
	}

	@:noCompletion private function set_ppem(value:Vector2):Vector2
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro) nativeFont()?.setScale(Std.int(value.x), Std.int(value.y), true); #end
		return value;
	}

	@:noCompletion private function get_scale():Vector2
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		final value = nativeFont()?.scale();
		return value == null ? null : new Vector2(value.x, value.y);
		#else
		return null;
		#end
	}

	@:noCompletion private function set_scale(value:Vector2):Vector2
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro) nativeFont()?.setScale(Std.int(value.x), Std.int(value.y), false); #end
		return value;
	}

	#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
	private inline function state():HarfBuzzFontState return cast this;

	@:allow(lime.text.harfbuzz.HB)
	@:allow(lime.text.harfbuzz.HBFTFont)
	private inline function nativeFont():NativeHarfBuzzFont return state()?.native;

	private function vector(operation:Int, glyph:Int, second:Int, direction:HBDirection):Vector2
	{
		final result = nativeFont()?.glyphVector(operation, glyph, second, direction);
		return result == null ? null : new Vector2(result.x, result.y);
	}
	#end
}

#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
@:noCompletion
class HarfBuzzFontState extends ManagedHandle
{
	public static final EMPTY:HBFont = new CFFIPointer(new HarfBuzzFontState(HBFace.empty, null, new NativeHarfBuzzFont(null)));
	public final native:NativeHarfBuzzFont;
	public final face:HBFace;
	public final parent:HBFont;

	public function new(face:HBFace, parent:HBFont, native:NativeHarfBuzzFont)
	{
		super();
		this.face = face;
		this.parent = parent;
		this.native = native;
	}
}
#end
#end
