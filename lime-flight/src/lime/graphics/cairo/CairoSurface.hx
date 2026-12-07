package lime.graphics.cairo;

#if (hl || cpp)
import flighthost.CairoImageContext;
import lime.system.CFFIPointer;
import lime.utils.DataPointer;

@:allow(lime.graphics.cairo.Cairo)
@:allow(lime.graphics.cairo.CairoImageSurface)
abstract CairoSurface(CFFIPointer) from CFFIPointer to CFFIPointer
{
	private function new(storage:ImageSurfaceStorage) this = cast storage;

	public function flush():Void (cast this:ImageSurfaceStorage).context.flush();
}

@:noCompletion
typedef ImageSurfaceStorage =
{
	final context:CairoImageContext;
	final data:DataPointer;
	final format:CairoFormat;
	final stride:Int;
}
#end
