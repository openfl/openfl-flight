package lime.graphics;

#if (openfl_flight_native_host && (hl || cpp))
import flighthost.NativeGLCommands;
import lime.graphics.opengl.ext.EXT_texture_compression_s3tc;
import lime.graphics.opengl.ext.EXT_texture_filter_anisotropic;
import lime.graphics.opengl.ext.IMG_texture_compression_pvrtc;
import lime.graphics.opengl.ext.OES_compressed_ETC1_RGB8_texture;

@:forward(MAX_TEXTURE_SIZE, MAX_VIEWPORT_DIMS, VIEWPORT, VENDOR, VERSION, RENDERER, SHADING_LANGUAGE_VERSION, COLOR_BUFFER_BIT, DEPTH_BUFFER_BIT,
	STENCIL_BUFFER_BIT, SCISSOR_TEST, getParameter, getInteger, getError, clear, clearColor, flush, viewport, scissor, enable, disable, isEnabled,
	activeTexture, blendEquation, blendFunc, clearDepth, clearStencil, colorMask, cullFace, depthFunc, depthMask, disableVertexAttribArray,
	enableVertexAttribArray, frontFace, generateMipmap, getSupportedExtensions, stencilFunc, stencilMask, stencilOpSeparate,
	texParameteri)
@:transitive
abstract OpenGLRenderContext(NativeGLCommands) from NativeGLCommands to NativeGLCommands
{
	public function getExtension(name:String):Dynamic
	{
		return switch (name)
		{
			case "EXT_texture_compression_s3tc": this.getExtensionObject(name, () -> @:privateAccess new EXT_texture_compression_s3tc());
			case "EXT_texture_filter_anisotropic": this.getExtensionObject(name, () -> @:privateAccess new EXT_texture_filter_anisotropic());
			case "IMG_texture_compression_pvrtc": this.getExtensionObject(name, () -> @:privateAccess new IMG_texture_compression_pvrtc());
			case "OES_compressed_ETC1_RGB8_texture": this.getExtensionObject(name, () -> @:privateAccess new OES_compressed_ETC1_RGB8_texture());
			default: this.getExtension(name);
		};
	}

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
