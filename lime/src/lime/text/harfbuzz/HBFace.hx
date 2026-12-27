package lime.text.harfbuzz;

#if (!lime_doc_gen || lime_harfbuzz)
import lime.system.CFFIPointer;
#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
import lime._internal.flight.FontFamily;
import haxe.io.Bytes;
import lime.system.CFFIPointer.ManagedHandle;
import lime.utils.Bytes as LimeBytes;
import lime.utils.DataPointer;
#end

abstract HBFace(CFFIPointer) from CFFIPointer to CFFIPointer
{
	public static var empty(get, never):HBFace;

	public var glyphCount(get, set):Int;
	public var immutable(get, never):Bool;
	public var index(get, set):Int;
	public var upem(get, set):Int;

	public function new(blob:HBBlob, index:Int)
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		blob.makeImmutable();
		this = new CFFIPointer(new FaceState(blob, index));
		#else
		this = null;
		#end
	}

	#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
	private inline function state():FaceState
	{
		return cast this;
	}

	@:allow(lime.text.harfbuzz.HBFont)
	private function forFont():{bytes:Bytes, index:Int, upem:Int, glyphs:Int}
	{
		final face = state();
		lockForFont();
		return {bytes: face.copyBytes(), index: face.tableIndex, upem: face.readUnitsPerEm(), glyphs: face.readGlyphCount()};
	}

	@:allow(lime.text.harfbuzz.HBFTFont)
	private inline function lockForFont():Void state().immutable = true;
	#end

	private static inline function get_empty():HBFace
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		return new CFFIPointer(FaceState.EMPTY);
		#else
		return null;
		#end
	}

	@:noCompletion private inline function get_glyphCount():Int
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		return state().readGlyphCount();
		#else
		return 0;
		#end
	}

	@:noCompletion private inline function set_glyphCount(value:Int):Int
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		final face = state();
		if (!face.immutable) face.glyphCount = value;
		#end
		return value;
	}

	@:noCompletion private inline function get_immutable():Bool
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		return state().immutable;
		#else
		return false;
		#end
	}

	@:noCompletion private inline function get_index():Int
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		return state().index;
		#else
		return 0;
		#end
	}

	@:noCompletion private inline function set_index(value:Int):Int
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		final face = state();
		if (!face.immutable) face.index = value;
		#end
		return value;
	}

	@:noCompletion private inline function get_upem():Int
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		return state().readUnitsPerEm();
		#else
		return 0;
		#end
	}

	@:noCompletion private inline function set_upem(value:Int):Int
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		final face = state();
		if (!face.immutable) face.upem = value;
		#end
		return value;
	}
}

#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
@:allow(lime.text.harfbuzz.HBFace)
private class FaceState extends ManagedHandle
{
	public static final EMPTY = new FaceState(HBBlob.empty, 0, true);

	public var immutable:Bool;
	public var glyphCount:Int = -1;
	public var index:Int;
	public var upem:Int = 0;

	private final blob:HBBlob;
	private final tableIndex:Int;

	public function new(blob:HBBlob, index:Int, immutable:Bool = false)
	{
		super();
		this.blob = blob;
		this.index = index;
		this.tableIndex = index & 0xFFFF;
		this.immutable = immutable;
	}

	public function readGlyphCount():Int
	{
		if (glyphCount == -1) glyphCount = readMetric("maxp", 4, 0);
		return glyphCount;
	}

	public function readUnitsPerEm():Int
	{
		if (upem == 0)
		{
			final metric = readMetric("head", 18, 1000);
			upem = metric == 0 ? 1000 : metric;
		}
		return upem;
	}

	private function copyBytes():Bytes
	{
		return blob.length == 0 ? null : LimeBytes.__fromNativePointer(blob.data, blob.length);
	}

	private function readMetric(tag:String, field:Int, fallback:Int):Int
	{
		if (blob.length == 0) return fallback;
		final data = blob.data;
		final buffer = DataPointer.__hasBuffer(data);
		final bytes = buffer ? DataPointer.__bytesOf(data) : copyBytes();
		final start = buffer ? DataPointer.__offsetOf(data) : 0;
		final table = FontFamily.table(bytes, blob.length, tag, tableIndex, start);
		if (table == null || table.length < field + 2) return fallback;
		final offset = table.offset + field;
		return (bytes.get(offset) << 8) | bytes.get(offset + 1);
	}
}
#end
#end
