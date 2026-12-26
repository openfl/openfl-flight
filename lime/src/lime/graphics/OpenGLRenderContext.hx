package lime.graphics;

#if (openfl_flight_native_host && (hl || cpp))
import lime._internal.flight.NativeGLCommands;
import lime._internal.backend.native.NativeOpenGLRenderContext;
import lime.graphics.opengl.GL;

@:access(lime.graphics.RenderContext)
@:forward()
@:transitive
abstract OpenGLRenderContext(NativeOpenGLRenderContext) from NativeOpenGLRenderContext to NativeOpenGLRenderContext
{
	@:from private static function fromRenderContext(context:RenderContext):OpenGLRenderContext return context.gl;
	@:from private static function fromGL(gl:Class<GL>):OpenGLRenderContext return GL.context;

	@:from private static function fromCommands(commands:NativeGLCommands):OpenGLRenderContext
	{
		return (commands : NativeOpenGLRenderContext);
	}

	@:to private inline function toCommands():NativeGLCommands return this;
}
#else
@:forward()
@:transitive
abstract OpenGLRenderContext(Dynamic) from Dynamic to Dynamic
{
	@:from private static function fromRenderContext(context:RenderContext):OpenGLRenderContext return null;
}
#end
