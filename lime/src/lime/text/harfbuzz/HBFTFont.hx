package lime.text.harfbuzz;

#if (!lime_doc_gen || lime_harfbuzz)
import lime.system.CFFIPointer;
import lime.text.Font;
#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
import lime._internal.flight.CairoImageContext.NativeFreeTypeFont;
import lime._internal.flight.CairoImageContext.NativeHarfBuzzFont;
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
		// Over the font's own FreeType face, as Lime makes it, so it is at the font's size and variation
		final ft = Std.downcast(font?.src, NativeFreeTypeFont);
		if (ft != null)
		{
			final native = new NativeHarfBuzzFont(null, 0, 0, -1, true, -1, null, ft);
			if (native.isAvailable())
			{
				final bytes = ft.bytes;
				final blob = new HBBlob(DataPointer.fromBytes(bytes), bytes.length, HBMemoryMode.DUPLICATE);
				final face = new HBFace(blob, @:privateAccess font.__fontFaceIndex);
				face.lockForFont();
				this = new CFFIPointer(new HarfBuzzFontState(face, HBFont.empty, native));
			}
		}
		#end
	}

	#if (lime >= "8.4.0-rc.1")
	/**
		Tells HarfBuzz the size of the font's FreeType face has changed, as
		`hb_ft_font_changed()` does, so the font takes up its new scale.
	**/
	public function changed():Void
	{
		#if (lime_cffi && lime_harfbuzz && (hl || cpp) && !macro)
		this.nativeFont()?.changed();
		#end
	}
	#end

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
