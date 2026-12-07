package lime.graphics.cairo;

#if (hl || cpp)
import flighthost.CairoImageContext.NativeCairoFontFace;
import lime.system.CFFIPointer;

abstract CairoFontFace(CFFIPointer) from CFFIPointer to CFFIPointer
{
	@:noCompletion private function new()
	{
		this = null;
	}

	public function status():CairoStatus return (cast this:NativeCairoFontFace).status();
}
#end
