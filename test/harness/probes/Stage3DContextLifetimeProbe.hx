import lime.graphics.opengl.GL;
import lime.graphics.opengl.GLBuffer;
import lime.graphics.opengl.GLFramebuffer;
import lime.graphics.opengl.GLProgram;
import lime.graphics.opengl.GLRenderbuffer;
import lime.graphics.opengl.GLTexture;
import openfl.display.Application;
import openfl.display3D.Context3D;
import openfl.events.ErrorEvent;
import openfl.events.Event;
import openfl.utils.AGALMiniAssembler;
import openfl.Vector;
#if (js && html5)
import js.html.webgl.WebGL2RenderingContext as RenderGL;
#else
import lime.graphics.OpenGLRenderContext as RenderGL;
#end

class Stage3DContextLifetimeProbe
{
	static function main():Void
	{
		final lime = new lime.app.Application();
		final app = new Application();
		final window = app.createWindow(cast {width: 64, height: 48 #if sys, storageRoot: Sys.args()[0], flightBackend: "sdl" #end});
		final render = lime.window.context;
		final gl:RenderGL = #if (js && html5) cast render.webgl2 #else render #end;
		check(gl != null, "The window must provide GL for the Stage3D lifetime probe.");
		final other = @:privateAccess new Context3D(window.stage);
		#if openfl_flight_native_host
		final native = @:privateAccess window.__openDesktopGl();
		@:privateAccess other.__attachGL(native, native);
		#else
		@:privateAccess other.__attachGL(gl, gl);
		#end
		final otherBuffer = other.createIndexBuffer(3);
		otherBuffer.uploadFromVector(Vector.ofArray([0, 1, 2]), 0, 3);
		final otherName:GLBuffer = @:privateAccess otherBuffer.__id;
		final layer = window.stage.stage3Ds[0];
		var creates = 0;
		var first:Context3D = null;
		#if sys
		var finished = false;
		#end
		layer.addEventListener(ErrorEvent.ERROR, (error:ErrorEvent) -> throw error.text);
		layer.addEventListener(Event.CONTEXT3D_CREATE, _ -> {
			final context = layer.context3D;
			switch (++creates)
			{
				case 1:
					first = context;
					context.configureBackBuffer(32, 32, 0, true);
					final index = context.createIndexBuffer(3);
					final vertex = context.createVertexBuffer(3, 4);
					index.uploadFromVector(Vector.ofArray([0, 1, 2]), 0, 3);
					vertex.uploadFromVector(Vector.ofArray([-1., -1., 0., 1., 1., -1., 0., 1., 0., 1., 0., 1.]), 0, 3);
					final texture = context.createRectangleTexture(8, 8, BGRA, true);
					context.setRenderToTexture(texture, true);
					context.clear(1, 0, 0, 1);
					final shader = new AGALMiniAssembler().assemble2(context, 1, "mov op, va0", "mov oc, fc0");
					final indexName:GLBuffer = @:privateAccess index.__id;
					final vertexName:GLBuffer = @:privateAccess vertex.__id;
					final textureName:GLTexture = @:privateAccess texture.__glTexture;
					final depthName:GLRenderbuffer = @:privateAccess texture.__depthStencil;
					final framebufferName:GLFramebuffer = @:privateAccess texture.__framebuffer;
					final programName:GLProgram = @:privateAccess shader.__glProgram;
					check(gl.isBuffer(indexName) && gl.isBuffer(vertexName) && gl.isTexture(textureName) && gl.isRenderbuffer(depthName)
						&& gl.isFramebuffer(framebufferName) && gl.isProgram(programName), "The context must allocate its own GL objects.");
					context.dispose();
					check(layer.context3D == null && creates == 1, "Disposal must clear the layer before asynchronous recreation.");
					check(!gl.isBuffer(indexName) && !gl.isBuffer(vertexName) && !gl.isTexture(textureName) && !gl.isRenderbuffer(depthName)
						&& !gl.isFramebuffer(framebufferName) && !gl.isProgram(programName), "Disposal must release all owned GL objects.");
					check(gl.isBuffer(otherName), "One Stage3D context must preserve another context's resources on the same GL device.");
					index.dispose();
					vertex.dispose();
					texture.dispose();
					shader.dispose();
				case 2:
					check(context != first && context != null && first.driverInfo.indexOf("(Disposed)") >= 0,
						"A new context must be published after disposing the original one.");
					context.dispose(false);
					haxe.Timer.delay(() -> {
						check(creates == 2 && layer.context3D == null && gl.getError() == GL.NO_ERROR,
							"dispose(false) must leave the layer empty without a GL error.");
						other.dispose(false);
						check(!gl.isBuffer(otherName), "A standalone context must also release its owned resources.");
						#if js
						js.Browser.document.body.dataset.stage3dLifetime = "pass";
						#else
						finished = true;
						Sys.println("PASS Stage3D context disposal and recreation");
						#end
						window.close();
					}, 50);
				default:
					throw "The layer dispatched an unexpected context creation.";
			}
		});
		layer.requestContext3D();
		#if sys
		app.exec();
		check(finished, "The window exited before verifying context disposal.");
		#end
	}

	private static function check(value:Bool, message:String):Void
	{
		if (!value) throw message;
	}
}
