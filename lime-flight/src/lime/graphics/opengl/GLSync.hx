package lime.graphics.opengl;

#if (openfl_flight_native_host && (hl || cpp))
import flighthost.NativeGLSync;
import lime.system.CFFIPointer;
import lime.system.CFFIPointer.ManagedHandle;

@:access(lime._internal.backend.native.NativeCFFI)
abstract GLSync(CFFIPointer) from CFFIPointer to CFFIPointer
{
	@:allow(lime.graphics.OpenGLRenderContext)
	private static function wrap(sync:NativeGLSync):GLSync
	{
		return sync == null ? null : cast new SyncHandle(sync);
	}

	@:allow(lime.graphics.OpenGLRenderContext)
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
