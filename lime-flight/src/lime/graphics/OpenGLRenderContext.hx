package lime.graphics;

#if (openfl_flight_native_host && (hl || cpp))
import flighthost.NativeGLCommands;

@:forward(MAX_TEXTURE_SIZE, MAX_VIEWPORT_DIMS, VIEWPORT, VENDOR, VERSION, RENDERER, SHADING_LANGUAGE_VERSION, COLOR_BUFFER_BIT, DEPTH_BUFFER_BIT,
	STENCIL_BUFFER_BIT, SCISSOR_TEST, getParameter, getInteger, getError, clear, clearColor, flush, viewport, scissor, enable, disable, isEnabled)
@:transitive
abstract OpenGLRenderContext(NativeGLCommands) from NativeGLCommands to NativeGLCommands
{
	@:from private static function fromRenderContext(context:RenderContext):OpenGLRenderContext
	{
		return context.gl;
	}

	@:from private static function fromGL(gl:Class<lime.graphics.opengl.GL>):OpenGLRenderContext
	{
		return lime.graphics.opengl.GL.context;
	}
}
#end
