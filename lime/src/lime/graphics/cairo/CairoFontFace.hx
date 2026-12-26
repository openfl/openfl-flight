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
#end
