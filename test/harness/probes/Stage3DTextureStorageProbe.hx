#if (js && html5)
import js.html.webgl.WebGL2RenderingContext as RenderGL;
#else
import lime.graphics.OpenGLRenderContext as RenderGL;
#end
import lime.graphics.opengl.GL;
import lime.graphics.opengl.GLFramebuffer;
import lime.graphics.opengl.GLRenderbuffer;
import lime.graphics.opengl.GLTexture;
import openfl.display.Application;
import openfl.display3D.Context3D;

class Stage3DTextureStorageProbe
{
	static function main():Void
	{
		#if harness_capture
		trace(harness.CaptureProvenance.requireReference());
		#else
		final lime = new lime.app.Application();
		#end
		final app = new Application();
		final window = app.createWindow(cast {width: 64, height: 48 #if (!harness_capture && sys), storageRoot: Sys.args()[0], flightBackend: "sdl" #end});
		final render = #if harness_capture window.context #else lime.window.context #end;
		final gl:RenderGL = #if (js && html5) cast render.webgl2 #else render #end;
		final context = @:privateAccess new Context3D(window.stage);
		#if (!harness_capture && openfl_flight_native_host)
		final native = @:privateAccess window.__openDesktopGl();
		@:privateAccess context.__attachGL(native, native);
		#elseif !harness_capture
		@:privateAccess context.__attachGL(gl, gl);
		#end
		#if !harness_capture
		final previousRead = gl.createFramebuffer();
		final previousDraw = gl.createFramebuffer();
		final previousDepth = gl.createRenderbuffer();
		gl.bindFramebuffer(GL.READ_FRAMEBUFFER, previousRead);
		gl.bindFramebuffer(GL.DRAW_FRAMEBUFFER, previousDraw);
		gl.bindRenderbuffer(GL.RENDERBUFFER, previousDepth);
		#end
		final plain = context.createTexture(8, 4, BGR_PACKED, false);
		final optimized = context.createTexture(8, 4, RGBA_HALF_FLOAT, true);
		final rectangle = context.createRectangleTexture(8, 4, BGRA_PACKED, true);
		final cube = context.createCubeTexture(8, BGRA, true);
		#if harness_capture
		check((@:privateAccess plain.__glFramebuffer) == null && (@:privateAccess cube.__glFramebuffer) == null,
			"Regular 2D and optimized cube textures must create framebuffers lazily.");
		final format = @:privateAccess plain.__internalFormat;
		check(format == (@:privateAccess optimized.__internalFormat) && format == (@:privateAccess rectangle.__internalFormat)
			&& format == (@:privateAccess cube.__internalFormat), "The texture factories must use the backend's default uncompressed format.");
		final optimizedFramebuffer:GLFramebuffer = @:privateAccess optimized.__glFramebuffer;
		final rectangleFramebuffer:GLFramebuffer = @:privateAccess rectangle.__glFramebuffer;
		final optimizedDepth:GLRenderbuffer = @:privateAccess optimized.__glDepthRenderbuffer;
		final rectangleDepth:GLRenderbuffer = @:privateAccess rectangle.__glDepthRenderbuffer;
		#else
		#if js
		check(gl.getParameter(GL.READ_FRAMEBUFFER_BINDING) == previousRead && gl.getParameter(GL.DRAW_FRAMEBUFFER_BINDING) == previousDraw
			&& gl.getParameter(GL.RENDERBUFFER_BINDING) == previousDepth, "Framebuffer preparation must preserve GL bindings.");
		#else
		check(gl.getInteger(GL.READ_FRAMEBUFFER_BINDING) == (@:privateAccess previousRead.id)
			&& gl.getInteger(GL.DRAW_FRAMEBUFFER_BINDING) == (@:privateAccess previousDraw.id)
			&& gl.getInteger(GL.RENDERBUFFER_BINDING) == (@:privateAccess previousDepth.id), "Framebuffer preparation must preserve GL bindings.");
		#end
		gl.bindFramebuffer(GL.FRAMEBUFFER, null);
		gl.bindRenderbuffer(GL.RENDERBUFFER, null);
		gl.deleteFramebuffer(previousRead);
		gl.deleteFramebuffer(previousDraw);
		gl.deleteRenderbuffer(previousDepth);
		check((@:privateAccess plain.__framebuffer) == null && (@:privateAccess cube.__framebuffer) == null,
			"Regular 2D and optimized cube textures must create framebuffers lazily.");
		final format = @:privateAccess plain.__glInternalFormat;
		check(format == (@:privateAccess optimized.__glInternalFormat) && format == (@:privateAccess rectangle.__glInternalFormat)
			&& format == (@:privateAccess cube.__glInternalFormat), "The texture factories must use the backend's default uncompressed format.");
		final optimizedFramebuffer:GLFramebuffer = @:privateAccess optimized.__framebuffer;
		final rectangleFramebuffer:GLFramebuffer = @:privateAccess rectangle.__framebuffer;
		final optimizedDepth:GLRenderbuffer = @:privateAccess optimized.__depthStencil;
		final rectangleDepth:GLRenderbuffer = @:privateAccess rectangle.__depthStencil;
		#end
		for (framebuffer in [optimizedFramebuffer, rectangleFramebuffer])
		{
			check(framebuffer != null && gl.isFramebuffer(framebuffer), "Optimized texture storage must have a live framebuffer.");
			gl.bindFramebuffer(GL.FRAMEBUFFER, framebuffer);
			check(gl.checkFramebufferStatus(GL.FRAMEBUFFER) == GL.FRAMEBUFFER_COMPLETE, "The prepared framebuffer must be complete.");
		}
		gl.bindFramebuffer(GL.FRAMEBUFFER, null);
		check(gl.isRenderbuffer(optimizedDepth) && gl.isRenderbuffer(rectangleDepth), "Optimized texture storage must reserve depth and stencil.");
		final alpha = context.createTexture(8, 4, BGRA, false);
		final alphaName:GLTexture = #if harness_capture @:privateAccess alpha.__textureID #else @:privateAccess alpha.__glTexture #end;
		@:privateAccess plain.__alphaTexture = alpha;
		plain.dispose();
		check(!gl.isTexture(alphaName), "A texture must release its alpha attachment.");
		optimized.dispose();
		optimized.dispose();
		rectangle.dispose();
		cube.dispose();
		check(!gl.isFramebuffer(optimizedFramebuffer) && !gl.isFramebuffer(rectangleFramebuffer)
			&& !gl.isRenderbuffer(optimizedDepth) && !gl.isRenderbuffer(rectangleDepth) && gl.getError() == GL.NO_ERROR,
			"Disposal must release optimized render attachments without GL errors.");
		#if js
		js.Browser.document.body.dataset.stage3dTexture = "pass";
		#else
		Sys.println("PASS Stage3D texture storage and disposal");
		#end
		window.close();
	}

	private static function check(value:Bool, message:String):Void
	{
		if (!value) throw message;
	}
}
