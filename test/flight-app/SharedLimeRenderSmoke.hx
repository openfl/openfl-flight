import lime.graphics.RenderContext;
#if (js && html5)
import lime.graphics.WebGL2RenderContext;
import lime.graphics.WebGLRenderContext;
import lime.graphics.opengl.GL;
import lime.graphics.opengl.GLProgram;
import lime.graphics.opengl.ext.ANGLE_instanced_arrays;
import lime.graphics.opengl.ext.OES_vertex_array_object;
import lime.graphics.opengl.ext.WEBGL_lose_context;
import lime.utils.UInt8Array;
#elseif openfl_flight_native_host
import lime.graphics.opengl.GL;
import lime.graphics.opengl.ext.EXT_texture_filter_anisotropic;
#end

class SharedLimeRenderSmoke
{
	static function main():Void
	{
		final lime = new LimeRenderApplication();
		final removed = new LimeRenderApplication();
		lime.addModule(removed);
		lime.onUpdate.dispatch(1);
		lime.removeModule(removed);
		if (lime.updates != 1 || removed.updates != 1) throw "The registered application missed its update.";

		final app = new openfl.display.Application();
		final parameters = {fixture: "shared render"};
		final window = app.createWindow({width: 160, height: 100, parameters: parameters
			#if !html5
			, storageRoot: Sys.args()[0], flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")
			#end
		});
		final shared = lime.window;
		final context = shared.context;
		if (context == null || context != window.context || context.window != shared)
			throw "The facades did not share the Lime window's render context.";
		if (shared.stage == null || shared.stage != window.stage) throw "Lime did not expose the borrowed Stage.";
		if (shared.id < 0 || shared.parameters != parameters || shared.toString() != "[object Window]")
			throw "The Lime window lost its identity or creation parameters.";
		shared.title = "Lime title";
		if (window.title != "Lime title") throw "The Lime title did not reach the host.";
		window.title = "Shared title";
		if (shared.title != "Shared title") throw "Lime did not observe the updated host title.";
		shared.visible = false;
		if (!shared.hidden || window.visible) throw "The shared window did not hide.";
		window.visible = true;
		if (shared.hidden || !shared.visible) throw "Lime did not observe its window becoming visible.";
		shared.frameRate = 30;
		if (window.frameRate != 30 || shared.frameRate != 30) throw "The frame rate did not reach the host.";
		#if html5
		shared.frameRate = 0;
		if (window.frameRate != 1 || shared.frameRate != 0) throw "Expected Lime's one-second frame interval.";
		shared.frameRate = 120;
		if (window.frameRate != 0 || shared.frameRate != 60) throw "Expected the browser's native animation cadence.";
		#end
		var renders = 0;
		var lost = false;
		var restored = false;

		#if html5
		checkWebGL(context);
		checkWebGL1Extensions();
		final loss:WEBGL_lose_context = GL.getExtension("WEBGL_lose_context");
		if (loss == null) throw "WEBGL_lose_context is required by this probe.";
		shared.onRenderContextLost.add(() -> {
			if (shared.context != null || lime.lost != 1) throw "Context was still live during the loss notification.";
			if (GL.context != null) throw "Lime GL retained the lost browser context.";
			lost = true;
			js.Browser.window.setTimeout(() -> loss.restoreContext(), 0);
		});
		shared.onRenderContextRestored.add(value -> {
			if (!lost || value != context || shared.context != value || lime.restored != 1)
				throw "The restored context was unavailable during notification.";
			if (GL.context == null || GL.getParameter(GL.MAX_TEXTURE_SIZE) < 2048) throw "Lime GL did not restore the driver limit.";
			restored = true;
		});
		#elseif openfl_flight_native_host
		if (context.type == OPENGL)
		{
			if (GL.context == null || GL.type != context.type || GL.version < 2 || GL.getParameter(GL.MAX_TEXTURE_SIZE) < 2048)
				throw "Lime GL did not expose the active SDL context and driver limit.";
			final extensions = GL.getSupportedExtensions();
			if (extensions.length == 0 || GL.getExtension("openfl_invalid_extension") != null || GL.getError() != 0)
				throw "Lime GL did not expose the driver extension list.";
			if (extensions.contains("EXT_texture_filter_anisotropic"))
			{
				final extension:EXT_texture_filter_anisotropic = GL.getExtension("EXT_texture_filter_anisotropic");
				if (extension == null || extension.MAX_TEXTURE_MAX_ANISOTROPY_EXT != 0x84FF || GL.getExtension("EXT_texture_filter_anisotropic") != extension)
					throw "Lime GL did not provide the driver's typed extension object.";
			}
		}
		#end

		lime.onExit.add(code -> {
			if (code != 0 || lime.exits != 1 || removed.exits != 0 || removed.updates != 1)
				throw "Module exit was not delivered once to the active application.";
			#if html5
			if (!lost || !restored || renders < 2) throw "The browser did not render before and after context loss.";
			js.Browser.document.body.dataset.flightApp = "pass";
			#else
			if (renders != 1) throw "The desktop rendered again after closing from onRender.";
			Sys.println("PASS shared Lime render and module lifecycle");
			#end
		});

		shared.onRender.add(value -> {
			if (value != context || lime.renders != ++renders || lime.updates <= renders)
				throw "Expected one Lime render with the active context after the frame update.";
			#if html5
			if (renders == 1) loss.loseContext();
			if (lost && !restored) throw "Lime rendered during context loss.";
			if (restored) window.close();
			#else
			window.close();
			#end
		});
		if (lime.exec() != 0) throw "The shared application returned an unexpected exit code.";
		#if !html5
		if (lime.exits != 1) throw "The desktop loop exited without delivering Lime's exit hook.";
		#end
	}

	#if html5
	private static function checkWebGL(context:RenderContext):Void
	{
		final gl:WebGL2RenderContext = context;
		final web:WebGLRenderContext = context;
		final limit:Int = GL.getParameter(GL.MAX_TEXTURE_SIZE);
		if (limit < 2048 || web.getParameter(web.MAX_TEXTURE_SIZE) != limit || gl.getParameter(gl.MAX_TEXTURE_SIZE) != limit
			|| GL.type != WEBGL || GL.version != 2 || context.version != "2")
			throw "Lime GL did not expose the shared WebGL context and driver limit.";
		final buffer = GL.createBuffer();
		GL.bindBuffer(GL.ARRAY_BUFFER, buffer);
		GL.bufferDataWEBGL(GL.ARRAY_BUFFER, new UInt8Array([3, 7, 17, 41, 79]), GL.STATIC_DRAW, 1, 3);
		final destination = new UInt8Array(5);
		GL.getBufferSubDataWEBGL(GL.ARRAY_BUFFER, 0, destination, 1, 3);
		if ([for (i in 0...5) destination[i]].join(",") != "0,7,17,41,0") throw "Lime GL buffer offsets changed.";
		GL.bindBuffer(GL.ARRAY_BUFFER, null);
		GL.deleteBuffer(buffer);
		if (GL.isBuffer(buffer)) throw "Lime GL retained the deleted buffer.";
		final program = GLProgram.fromSources(web, "attribute vec4 pos; void main(){ gl_Position = pos; }",
			"void main(){ gl_FragColor = vec4(0.2, 0.4, 0.6, 1.0); }");
		if (!GL.getProgramParameter(program, GL.LINK_STATUS)) throw "Lime GL could not link a shader program.";
		GL.deleteProgram(program);
	}

	private static function checkWebGL1Extensions():Void
	{
		final native = js.Browser.document.createCanvasElement().getContextWebGL();
		final context:WebGL2RenderContext = cast native;
		final arrays:OES_vertex_array_object = context.getExtension("OES_vertex_array_object");
		final instancing:ANGLE_instanced_arrays = context.getExtension("ANGLE_instanced_arrays");
		if (arrays == null || instancing == null) throw "WebGL 1 did not expose its vertex array and instancing extensions.";
		final array = arrays.createVertexArrayOES();
		arrays.bindVertexArrayOES(array);
		instancing.vertexAttribDivisorANGLE(0, 1);
		if (!arrays.isVertexArrayOES(array) || context.getVertexAttrib(0, instancing.VERTEX_ATTRIB_ARRAY_DIVISOR_ANGLE) != 1)
			throw "The WebGL 1 extension did not keep its vertex state.";
		arrays.deleteVertexArrayOES(array);
		if (arrays.isVertexArrayOES(array)) throw "The WebGL 1 extension did not delete its vertex array.";
	}
	#end
}

private class LimeRenderApplication extends lime.app.Application
{
	public var updates(default, null) = 0;
	public var renders(default, null) = 0;
	public var exits(default, null) = 0;
	public var lost(default, null) = 0;
	public var restored(default, null) = 0;

	public override function update(deltaTime:Int):Void updates++;
	public override function render(context:RenderContext):Void renders++;
	public override function onModuleExit(code:Int):Void exits++;
	public override function onRenderContextLost():Void lost++;
	public override function onRenderContextRestored(context:RenderContext):Void restored++;
}
