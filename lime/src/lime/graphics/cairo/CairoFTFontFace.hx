package lime.graphics.cairo;

#if (hl || cpp)
import lime._internal.flight.CairoImageContext.NativeFreeTypeFont;
import lime.system.CFFIPointer;
import lime.text.Font;

abstract CairoFTFontFace(CairoFontFace) from CairoFontFace to CairoFontFace from CFFIPointer to CFFIPointer
{
	public static inline var FT_LOAD_FORCE_AUTOHINT = (1 << 5);

	@:noCompletion private function new()
	{
		this = null;
	}

	public static function create(face:Font, loadFlags:Int):CairoFTFontFace
	{
		// Over the font's own FreeType face, as Lime makes it, so Cairo draws the font's variation
		final ft = face == null ? null : Std.downcast(face.src, NativeFreeTypeFont);
		return ft == null ? cast null : cast ft.cairoFace(loadFlags);
	}
}
#elseif ((js && html5) || eval || neko)
import lime.system.CFFIPointer;
import lime.text.Font;

@:access(lime._internal.backend.native.NativeCFFI)
abstract CairoFTFontFace(CairoFontFace) from CairoFontFace to CairoFontFace from CFFIPointer to CFFIPointer
{
	public static inline var FT_LOAD_FORCE_AUTOHINT = (1 << 5);

	@:noCompletion private function new()
	{
		this = cast 0;
	}

	public static function create(face:Font, loadFlags:Int):CairoFTFontFace return cast 0;
}
#else
// Off the targets above, Lime 8.4.0's own declarations
#if (!lime_doc_gen || lime_cairo)
import lime._internal.backend.native.NativeCFFI;
import lime.system.CFFIPointer;
import lime.text.Font;

@:access(lime._internal.backend.native.NativeCFFI)
abstract CairoFTFontFace(CairoFontFace) from CairoFontFace to CairoFontFace from CFFIPointer to CFFIPointer
{
	public static inline var FT_LOAD_FORCE_AUTOHINT = (1 << 5);

	@:noCompletion private function new()
	{
		this = cast 0;
	}

	public static function create(face:Font, loadFlags:Int):CairoFTFontFace
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_ft_font_face_create(face.src, loadFlags);
		#else
		return cast 0;
		#end
	}
}
#end
#end
