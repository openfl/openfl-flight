package lime.graphics.cairo;

#if (hl || cpp)
import flighthost.CairoImageContext.NativeCairoFontFace;
import haxe.io.Bytes;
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
		if (face == null || !Std.isOfType(face.src, Bytes)) return cast null;
		return cast NativeCairoFontFace.fromFreeType(cast face.src, loadFlags);
	}
}
#elseif ((js && html5) || eval)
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
#end
