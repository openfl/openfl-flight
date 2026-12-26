package lime._internal.flight;

#if (openfl_flight_native_host && (hl || cpp))
@:noCompletion
@:unreflective
@:allow(lime._internal.flight.NativeGLCommands)
class NativeGLSync
{
	private final owner:NativeGLCommands;
	private var address:NativeGLSyncAddress;

	private function new(owner:NativeGLCommands)
	{
		this.owner = owner;
	}
}

@:noCompletion
typedef NativeGLSyncAddress = #if hl hl.Abstract<"openfl_gl_sync"> #else cpp.Star<cpp.Void> #end;
#end
