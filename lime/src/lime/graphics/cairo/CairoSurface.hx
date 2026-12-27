package lime.graphics.cairo;

#if (hl || cpp)
import lime._internal.flight.CairoImageContext;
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
#elseif ((js && html5) || eval || neko)
import lime.system.CFFIPointer;

@:access(lime._internal.backend.native.NativeCFFI)
abstract CairoSurface(CFFIPointer) from CFFIPointer to CFFIPointer
{
	public function flush():Void {}
}
#else
// Off the targets above, Lime 8.4.0's own declarations
#if (!lime_doc_gen || lime_cairo)
import lime._internal.backend.native.NativeCFFI;
import lime.system.CFFIPointer;

@:access(lime._internal.backend.native.NativeCFFI)
abstract CairoSurface(CFFIPointer) from CFFIPointer to CFFIPointer
{
	public function flush():Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_surface_flush(this);
		#end
	}
}
#end
#end
