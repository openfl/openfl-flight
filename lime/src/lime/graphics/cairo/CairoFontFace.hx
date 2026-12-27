package lime.graphics.cairo;

#if (hl || cpp)
import lime._internal.flight.CairoImageContext.NativeCairoFontFace;
import lime.system.CFFIPointer;

abstract CairoFontFace(CFFIPointer) from CFFIPointer to CFFIPointer
{
	@:noCompletion private function new()
	{
		this = null;
	}

	public function status():CairoStatus return (cast this:NativeCairoFontFace).status();
}
#elseif ((js && html5) || eval || neko)
import lime.system.CFFIPointer;

@:access(lime._internal.backend.native.NativeCFFI)
abstract CairoFontFace(CFFIPointer) from CFFIPointer to CFFIPointer
{
	@:noCompletion private function new()
	{
		this = null;
	}

	public function status():CairoStatus return 0;
}
#else
// Off the targets above, Lime 8.4.0's own declarations
#if (!lime_doc_gen || lime_cairo)
import lime._internal.backend.native.NativeCFFI;
import lime.system.CFFIPointer;

@:access(lime._internal.backend.native.NativeCFFI)
abstract CairoFontFace(CFFIPointer) from CFFIPointer to CFFIPointer
{
	@:noCompletion private function new()
	{
		this = null;
	}

	public function status():CairoStatus
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_font_face_status(this);
		#else
		return 0;
		#end
	}
}
#end
#end
