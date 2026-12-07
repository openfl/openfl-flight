package lime.graphics.cairo;

#if (hl || cpp)
import flighthost.CairoImageContext;
import lime.utils.DataPointer;

@:allow(lime.graphics.cairo.Cairo)
@:allow(lime.graphics.cairo.CairoImageSurface)
abstract CairoSurface(ImageSurfaceStorage)
{
	private function new(storage:ImageSurfaceStorage) this = storage;

	public function flush():Void this.context.flush();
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
