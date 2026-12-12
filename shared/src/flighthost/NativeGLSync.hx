package flighthost;

#if (openfl_flight_native_host && (hl || cpp))
@:noCompletion
@:unreflective
@:allow(flighthost.NativeGLCommands)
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
