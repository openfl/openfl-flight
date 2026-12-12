package lime.text.harfbuzz;

#if (!lime_doc_gen || lime_harfbuzz)
import lime.system.CFFIPointer;
import lime.text.Font;
#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
import flighthost.CairoImageContext.NativeHarfBuzzFont;
import haxe.io.Bytes;
import lime.text.harfbuzz.HBFont.HarfBuzzFontState;
import lime.utils.DataPointer;
#end

@:forward
@:access(lime.text.Font)
abstract HBFTFont(HBFont) to HBFont from CFFIPointer to CFFIPointer
{
	public var loadFlags(get, set):Int;

	public function new(font:Font)
	{
		this = null;
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		final bytes = Std.downcast(font?.src, Bytes);
		if (bytes != null)
		{
			final native = new NativeHarfBuzzFont(bytes, 0, 0, -1, true, font.rasterSize);
			if (native.isAvailable())
			{
				final blob = new HBBlob(DataPointer.fromBytes(bytes), bytes.length, HBMemoryMode.DUPLICATE);
				final face = new HBFace(blob, 0);
				face.lockForFont();
				this = new CFFIPointer(new HarfBuzzFontState(face, HBFont.empty, native));
			}
		}
		#end
	}

	@:noCompletion private function get_loadFlags():Int
	{
		return #if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro) this.nativeFont()?.getLoadFlags() ?? 0 #else 0 #end;
	}

	@:noCompletion private function set_loadFlags(value:Int):Int
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro) this.nativeFont()?.setLoadFlags(value); #end
		return value;
	}
}
#end
