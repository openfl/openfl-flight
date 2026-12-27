package lime.graphics.opengl;

#if ((js && html5) || (openfl_flight_native_host && (hl || cpp)))
#if (openfl_flight_native_host && (hl || cpp))
import lime._internal.flight.NativeGLSync;
import lime.system.CFFIPointer;
import lime.system.CFFIPointer.ManagedHandle;

@:access(lime._internal.backend.native.NativeCFFI)
abstract GLSync(CFFIPointer) from CFFIPointer to CFFIPointer
{
	@:allow(lime._internal.backend.native.NativeOpenGLRenderContext)
	private static function wrap(sync:NativeGLSync):GLSync
	{
		return sync == null ? null : cast new SyncHandle(sync);
	}

	@:allow(lime._internal.backend.native.NativeOpenGLRenderContext)
	private function unwrap():NativeGLSync
	{
		return Std.downcast((this : Dynamic), SyncHandle)?.sync;
	}
}

private class SyncHandle extends ManagedHandle
{
	public final sync:NativeGLSync;

	public function new(sync:NativeGLSync)
	{
		super();
		this.sync = sync;
	}
}
#elseif (js && html5 && !doc_gen)
@:native("WebGLSync")
extern class GLSync {}
#else
typedef GLSync = Dynamic;
#end
#else
// Off the targets above, Lime 8.4.0's own declarations
#if (!lime_doc_gen || lime_opengl || lime_opengles || lime_webgl)
#if ((lime_opengl || lime_opengles) && !doc_gen)
import lime._internal.backend.native.NativeCFFI;
import lime.system.CFFIPointer;

@:access(lime._internal.backend.native.NativeCFFI)
abstract GLSync(CFFIPointer) from CFFIPointer to CFFIPointer {}
#elseif (lime_webgl && !doc_gen)
@:native("WebGLSync")
extern class GLSync {}
#else
typedef GLSync = Dynamic;
#end
#end
#end
