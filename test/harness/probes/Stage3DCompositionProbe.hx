#if openfl_flight_web
import flight.esm.Signals;
import flight.esm.types.signals.Types.SignalConnection;
import js.lib.Uint8Array as UInt8Array;
import openfl.Lib;
import openfl.display.Application;
#else
import lime.graphics.RenderContext;
import lime.utils.UInt8Array;
#end
import openfl.Vector;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Sprite;
import openfl.display.Stage3D;
import openfl.display3D.Context3D;
import openfl.display3D.Context3DClearMask;
import openfl.display3D.IndexBuffer3D;
import openfl.display3D.Program3D;
import openfl.events.ErrorEvent;
import openfl.events.Event;
import openfl.geom.Matrix3D;
import openfl.geom.Rectangle;
import openfl.utils.AGALMiniAssembler;
import openfl.utils.ByteArray;

class Stage3DCompositionProbe extends Sprite
{
	private var layer:Stage3D;
	private var frame = 0;
	#if openfl_flight_web
	private var renderConnection:SignalConnection;

	static function main():Void
	{
		new Application().createWindow({width: 160, height: 100, allowHighDPI: true, context: {background: 0x111111}});
		Lib.current.addChild(new Stage3DCompositionProbe());
	}
	#end

	public function new()
	{
		super();
		if (stage == null) addEventListener(Event.ADDED_TO_STAGE, start);
		else start(null);
	}

	private function start(event:Event):Void
	{
		removeEventListener(Event.ADDED_TO_STAGE, start);
		graphics.beginFill(0x00FF00);
		graphics.drawRect(67, 47, 6, 6);
		graphics.endFill();
		#if openfl_flight_web
		final bitmap = new Bitmap(new BitmapData(6, 6, false, 0xFFFFFF00));
		bitmap.x = 10;
		bitmap.y = 86;
		bitmap.cacheAsBitmap = true;
		addChild(bitmap);
		#end
		layer = stage.stage3Ds[0];
		layer.x = 30.75;
		layer.y = 20.25;
		layer.addEventListener(ErrorEvent.ERROR, function(error:ErrorEvent) throw error.text);
		layer.addEventListener(Event.CONTEXT3D_CREATE, draw);
		layer.requestContext3D();
	}

	private function draw(event:Event):Void
	{
		var context = layer.context3D;
		final gl = @:privateAccess context.gl;
		final driver = 'OpenGL Vendor=${gl.getParameter(gl.VENDOR)} Version=${gl.getParameter(gl.VERSION)} Renderer=${gl.getParameter(gl.RENDERER)} GLSL=${gl.getParameter(gl.SHADING_LANGUAGE_VERSION)}';
		if (context.driverInfo != driver) throw "WebGL Context3D did not report the queried GL driver strings.";
		context.configureBackBuffer(80, 64, 4, true);
		if ((@:privateAccess context.__stageBuffers.back.sampleCount) <= 1) throw "Expected a multisample Stage3D back buffer";
		#if openfl_flight_web
		final limits = gl.getParameter(gl.MAX_VIEWPORT_DIMS);
		if (context.maxBackBufferWidth != limits[0] || context.maxBackBufferHeight != limits[1])
			throw "Stage3D did not report both WebGL viewport limits.";
		final back = @:privateAccess context.__stageBuffers.back;
		for (size in [[context.maxBackBufferWidth + 1, 64], [80, context.maxBackBufferHeight + 1]])
		{
			var rejected = false;
			try context.configureBackBuffer(size[0], size[1], 0, false) catch (error:openfl.errors.Error) rejected = error.message == "Bad Input Size";
			if (!rejected || (@:privateAccess context.__stageBuffers.back) != back || gl.getError() != gl.NO_ERROR)
				throw "Stage3D changed its WebGL back buffer while rejecting an oversized dimension.";
		}
		checkGpuMemory();
		checkCubeTargets(context);
		checkScissor(context);
		context.configureBackBuffer(80, 64, 4, true);
		#end
		checkBitmapBuffers(context);
		context.clear(0, 0, 1, 1);
		var program = new AGALMiniAssembler().assemble2(context, 1, "mov op, va0", "mov oc, fc0");
		context.setProgram(program);
		var vertices = context.createVertexBuffer(3, 4);
		vertices.uploadFromVector(Vector.ofArray([-0.8, -0.5, 0., 1., 0.8, -0.5, 0., 1., 0., 0.8, 0., 1.]), 0, 3);
		context.setVertexBufferAt(0, vertices);
		var indices = context.createIndexBuffer(3);
		indices.uploadFromVector(Vector.ofArray([0, 1, 2]), 0, 3);
		#if openfl_flight_web
		checkRegisterUploads(context, program, indices);
		context.clear(0, 0, 1, 1);
		#end
		context.setProgramConstantsFromVector(FRAGMENT, 0, Vector.ofArray([1.0, 0.0, 0.0, 1.0]));
		context.drawTriangles(indices);
		var texture = context.createRectangleTexture(16, 16, BGRA, true);
		context.setRenderToTexture(texture);
		context.clear(0, 1, 0, 1);
		var capture = new BitmapData(1, 1, false);
		context.drawToBitmapData(capture, new Rectangle(40, 21, 1, 1));
		if (capture.getPixel32(0, 0) != 0xFFFF0000) throw "Expected Stage3D back buffer readback";
		capture.dispose();
		context.present();
		texture.dispose();
		#if openfl_flight_web
		renderConnection = Signals.connectSignalTracked(cast stage.window.onRender, (render:lime._internal.flight.HostRenderContext) -> check(render.webgl));
		#else
		stage.window.onRender.add(checkLime, false, -100);
		#end
	}

	#if openfl_flight_web
	private function checkGpuMemory():Void
	{
		var dedicated = 512;
		var available = 300;
		final context = @:privateAccess new Context3D(null);
		@:privateAccess context.__attachGL({
			VERSION: 0x1F02,
			MAX_VIEWPORT_DIMS: 0x0D3A,
			getExtension: name -> name == "NVX_gpu_memory_info" ? {
				GPU_MEMORY_INFO_DEDICATED_VIDMEM_NVX: 0x9047,
				GPU_MEMORY_INFO_CURRENT_AVAILABLE_VIDMEM_NVX: 0x9049
			} : null,
			getParameter: parameter -> switch (parameter)
			{
				case 0x9047: cast dedicated;
				case 0x9049: cast available;
				case 0x0D3A: cast [64, 64];
				default: cast "WebGL 2";
			}
		});
		if (context.totalGPUMemory != 212 * 1024) throw "GPU memory should report the difference in bytes.";
		available = 256;
		if (context.totalGPUMemory != 256 * 1024) throw "GPU memory should read the available value on each request.";
		dedicated = 0;
		if (context.totalGPUMemory != 0) throw "Zero dedicated memory should produce a zero result.";
		context.dispose(false);
		if (context.totalGPUMemory != 0) throw "A disposed context should report zero GPU memory.";
	}

	private function checkRegisterUploads(context:Context3D, program:Program3D, indices:IndexBuffer3D):Void
	{
		final storage = haxe.io.Bytes.alloc(32);
		final values = [1.0, 0.0, 0.0, 1.0, 0.0, 0.0, 1.0, 1.0];
		for (index in 0...values.length) storage.setFloat(index * 4, values[index]);
		final bytes = ByteArray.fromBytes(storage);
		bytes.position = 3;
		final pixel = new BitmapData(1, 1, true, 0);
		final region = new Rectangle(40, 21, 1, 1);
		function checkColor(expected:UInt):Void
		{
			context.drawTriangles(indices);
			context.drawToBitmapData(pixel, region);
			if (pixel.getPixel32(0, 0) != expected) throw 'Incorrect Stage3D register color ${StringTools.hex(pixel.getPixel32(0, 0), 8)}.';
		}

		context.setProgramConstantsFromVector(FRAGMENT, 0, Vector.ofArray([0.0, 1.0, 0.0, 1.0]));
		context.setProgramConstantsFromByteArray(FRAGMENT, 0, 0, bytes, 16);
		checkColor(0xFF00FF00);
		context.setProgramConstantsFromByteArray(FRAGMENT, 0, -1, bytes, 16);
		checkColor(0xFF00FF00);
		context.setProgramConstantsFromByteArray(FRAGMENT, 0, 1, bytes, 17);
		checkColor(0xFF0000FF);
		context.setProgramConstantsFromByteArray(FRAGMENT, 0, -1, bytes, 0);
		checkColor(0xFFFF0000);
		if (bytes.position != 3) throw "Register uploads changed the ByteArray cursor.";
		final matrix = new Matrix3D(Vector.ofArray([0.0, 1.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0]));
		context.setProgramConstantsFromMatrix(FRAGMENT, 0, matrix, false);
		checkColor(0xFF00FF00);
		context.setProgramConstantsFromMatrix(FRAGMENT, 0, matrix, true);
		checkColor(0xFF0000FF);
		final late = new AGALMiniAssembler().assemble2(context, 1, "mov op, va0", "mov oc, fc2");
		context.setProgram(late);
		context.setProgramConstantsFromVector(FRAGMENT, 2, Vector.ofArray([0.0, 1.0, 0.0, 1.0]));
		checkColor(0xFF00FF00);
		context.setProgramConstantsFromByteArray(FRAGMENT, 0, -1, bytes, 0);
		checkColor(0x00000000);
		context.setProgram(program);
		context.setProgramConstantsFromVector(FRAGMENT, 0, Vector.ofArray([1.0, 1.0, 1.0, 1.0]));
		final channelColors:Array<UInt> = [0xFFFF0000, 0xFF00FF00, 0xFF0000FF, 0xFF000000];
		for (channel in 0...channelColors.length)
		{
			context.setColorMask(channel == 0, channel == 1, channel == 2, channel == 3);
			context.clear(0, 0, 0, channel == 3 ? 0 : 1);
			checkColor(channelColors[channel]);
		}
		context.setColorMask(true, true, true, true);
		late.dispose();
		pixel.dispose();
	}

	private function checkCubeTargets(context:Context3D):Void
	{
		final gl = @:privateAccess context.gl;
		final pixel = new UInt8Array(4);
		context.clear(0, 1, 0, 1);
		final cube = context.createCubeTexture(4, BGRA, true);
		final redFace = new BitmapData(4, 4, false, 0xFFFF0000);
		cube.uploadFromBitmapData(redFace, 0);
		redFace.dispose();
		context.setRenderToTexture(cube, false, 4, 0);
		@:privateAccess context.__withDrawTarget(() -> {
			if (gl.getParameter(gl.DEPTH_BITS) != 0 || gl.getParameter(gl.STENCIL_BITS) != 0)
				throw "The cube render target allocated depth or stencil storage without a request.";
		});
		context.setRenderToTexture(cube, true, 0, 4);
		context.clear(0, 0, 1, 1);
		@:privateAccess context.__withDrawTarget(() -> gl.readPixels(1, 1, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel));
		if (pixel[0] != 0 || pixel[2] != 255) throw "The second cube render target did not retain its blue pixels.";
		context.setRenderToTexture(cube, true, 4, 0);
		@:privateAccess context.__withDrawTarget(() -> {
			gl.readPixels(1, 1, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
			if (pixel[0] != 255 || pixel[2] != 0) throw "The first cube render target did not retain its red pixels.";
			if (gl.getParameter(gl.SAMPLES) != 0) throw "Cube render targets should remain single-sampled.";
			if (gl.getParameter(gl.DEPTH_BITS) <= 0 || gl.getParameter(gl.STENCIL_BITS) <= 0)
				throw "The cube render target is missing depth or stencil storage.";
		});
		context.setRenderToBackBuffer();
		final pixelData = new BitmapData(1, 1, true, 0);
		context.drawToBitmapData(pixelData, new Rectangle(1, 1, 1, 1));
		if (pixelData.getPixel32(0, 0) != 0xFF00FF00) throw "Cube rendering overwrote the Stage3D back buffer.";
		pixelData.dispose();
		cube.dispose();
	}

	private function checkScissor(context:Context3D):Void
	{
		if (stage.window.scale != js.Browser.window.devicePixelRatio) throw "The Stage3D window did not pick up the browser device scale.";
		final scale = #if openfl_dpi_aware 1 #else stage.window.scale #end;
		context.configureBackBuffer(32, 24, 0, false, true);
		final program = new AGALMiniAssembler().assemble2(context, 1, "mov op, va0", "mov oc, fc0");
		final vertices = context.createVertexBuffer(3, 4);
		vertices.uploadFromVector(Vector.ofArray([-1., -1., 0., 1., 3., -1., 0., 1., -1., 3., 0., 1.]), 0, 3);
		final indices = context.createIndexBuffer(3);
		indices.uploadFromVector(Vector.ofArray([0, 1, 2]), 0, 3);
		context.setProgram(program);
		context.setVertexBufferAt(0, vertices);
		context.setProgramConstantsFromVector(FRAGMENT, 0, Vector.ofArray([1., 0., 0., 1.]));

		final rect = new Rectangle(4.75, 3.75, 3.75, 2.75);
		final left = Std.int(rect.x * scale);
		final top = Std.int(rect.y * scale);
		final right = left + Std.int(rect.width * scale);
		final bottom = top + Std.int(rect.height * scale);
		context.setScissorRectangle(rect);
		rect.setTo(0, 0, 32, 24);
		context.clear(0, 0, 1, 1);
		context.drawTriangles(indices);
		final capture = new BitmapData(context.backBufferWidth, context.backBufferHeight, false);
		context.drawToBitmapData(capture);
		if (capture.getPixel32(left, top) != 0xFFFF0000 || capture.getPixel32(right - 1, bottom - 1) != 0xFFFF0000
			|| capture.getPixel32(left - 1, top) != 0xFF0000FF || capture.getPixel32(right, top) != 0xFF0000FF
			|| capture.getPixel32(left, bottom) != 0xFF0000FF)
			throw 'Incorrect Stage3D scissor on the back buffer at scale $scale.';

		final texture = context.createRectangleTexture(16, 16, BGRA, true);
		context.setRenderToTexture(texture);
		context.setScissorRectangle(new Rectangle(-2.75, 1.75, 7.75, 3.75));
		context.clear(0, 0, 1, 1);
		context.drawTriangles(indices);
		final gl = @:privateAccess context.gl;
		final pixels = new UInt8Array(4);
		final textureTop = Std.int(1.75 * scale);
		final textureRight = Std.int(-2.75 * scale) + Std.int(7.75 * scale);
		@:privateAccess context.__withDrawTarget(() -> {
			gl.readPixels(0, textureTop, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixels);
			if (pixels[0] != 255 || pixels[2] != 0) throw 'Stage3D did not clip the scissor at the texture edge at scale $scale.';
			gl.readPixels(textureRight, textureTop, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixels);
			if (pixels[0] != 0 || pixels[2] != 255) throw 'Stage3D drew past the texture scissor at scale $scale.';
		});

		context.setRenderToBackBuffer();
		context.setScissorRectangle(null);
		context.drawTriangles(indices);
		context.drawToBitmapData(capture);
		if (capture.getPixel32(0, 0) != 0xFFFF0000) throw "Stage3D retained the disabled texture scissor on the back buffer.";
		context.setVertexBufferAt(0, null);
		context.setProgram(null);
		indices.dispose();
		vertices.dispose();
		program.dispose();
		capture.dispose();
		texture.dispose();
	}
	#end

	private function checkBitmapBuffers(context:Context3D):Void
	{
		final bitmapData = new BitmapData(16, 16, true, 0);
		final target = new Bitmap(bitmapData);
		target.scaleX = 2;
		target.scaleY = 2;
		final quad = bitmapData.getIndexBuffer(context);
		if ((@:privateAccess quad.__numIndices) != 6 || bitmapData.getIndexBuffer(context) != quad) throw "Quad buffer was not cached.";
		for (oneAxis in [new Rectangle(4, 4, 0, 8), new Rectangle(4, 4, 8, 0)])
		{
			final indices = bitmapData.getIndexBuffer(context, oneAxis);
			final vertices = bitmapData.getVertexBuffer(context, oneAxis, target);
			if ((@:privateAccess indices.__numIndices) != 18 || (@:privateAccess vertices.__numVertices) != 8)
				throw "Single-axis scale-nine buffer has the wrong shape.";
		}
		final grid = new Rectangle(4, 4, 8, 8);
		final indices = bitmapData.getIndexBuffer(context, grid);
		final vertices = bitmapData.getVertexBuffer(context, grid, target);
		if ((@:privateAccess indices.__numIndices) != 54 || (@:privateAccess vertices.__numVertices) != 16
			|| bitmapData.getVertexBuffer(context, grid.clone(), target) != vertices)
			throw "Scale-nine vertex or index layout was not cached.";

		final program = new AGALMiniAssembler().assemble2(context, 1, "mul vt0, va0, vc0\nadd op, vt0, vc1", "mov oc, fc0");
		context.clear(0, 0, 0, 1);
		context.setProgram(program);
		context.setProgramConstantsFromVector(VERTEX, 0, Vector.ofArray([2 / 80, -2 / 64, 1., 1., -1., 1., 0., 0.]), 2);
		context.setProgramConstantsFromVector(FRAGMENT, 0, Vector.ofArray([0., 1., 1., 1.]));
		context.setVertexBufferAt(0, vertices, 0, FLOAT_3);
		context.drawTriangles(indices);
		final sample = new BitmapData(1, 1, false);
		context.drawToBitmapData(sample, new Rectangle(4, 4, 1, 1));
		if (sample.getPixel32(0, 0) != 0xFF00FFFF) throw "Scale-nine cache did not draw the requested pixels.";
		context.setVertexBufferAt(0, null);
		context.setProgram(null);
		program.dispose();
		sample.dispose();
		bitmapData.dispose();
	}

	private function check(gl:Dynamic):Void
	{
		var scale = stage.window.scale;
		var height = Std.int(stage.window.height * scale);
		var pixel = new UInt8Array(4);
		var expect = function(x:Int, y:Int, r:Int, g:Int, b:Int):Void {
			gl.readPixels(Std.int(x * scale), height - Std.int(y * scale) - 1, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
			var red:Int = pixel[0], green:Int = pixel[1], blue:Int = pixel[2];
			if (Math.abs(red - r) > 5 || Math.abs(green - g) > 5 || Math.abs(blue - b) > 5)
				throw 'Stage3D frame $frame at ($x, $y) expected ($r, $g, $b) and read (${pixel[0]}, ${pixel[1]}, ${pixel[2]})';
		};

		expect(10, 10, 17, 17, 17);
		expect(70, 50, 0, 255, 0);
		switch (frame++)
		{
			case 0:
				expect(30, 20, 17, 17, 17);
				if (scale == 1) expect(31, 20, 0, 0, 255);
				if (scale == 2) expect(31, 20, 17, 17, 17);
				expect(31, 21, 0, 0, 255);
				expect(70, 41, 255, 0, 0);
				expect(48, 44, 0, 0, 255);
				expect(35, 79, 0, 0, 255);
				layer.context3D.clear(0, 1, 1, 1);
			case 1:
				expect(70, 41, 255, 0, 0);
				layer.context3D.present();
			case 2:
				expect(70, 41, 0, 255, 255);
				layer.context3D.clear(0, 0, 0, 0, 1, 0, Context3DClearMask.DEPTH);
				layer.context3D.present();
			case 3:
				expect(70, 41, 0, 0, 0);
				layer.context3D.clear(0, 1, 1, 1);
				layer.context3D.present();
			case 4:
				expect(70, 41, 0, 255, 255);
				layer.visible = false;
			case 5:
				expect(70, 41, 17, 17, 17);
				if (gl.getError() != gl.NO_ERROR) throw "Stage3D presentation reported a GL error";
				#if openfl_flight_web
				Signals.disconnectSignalConnection(renderConnection);
				checkContextRecovery(gl);
				#else
				stage.window.onRender.remove(checkLime);
				reportPass();
				#end
		}
	}

	#if openfl_flight_web
	private function checkContextRecovery(gl:Dynamic):Void
	{
		final window = stage.window;
		final oldContext = layer.context3D;
		final driver = oldContext.driverInfo;
		final oldTexture = oldContext.createRectangleTexture(4, 4, BGRA, false);
		final oldVertices = oldContext.createVertexBuffer(3, 4);
		oldVertices.uploadFromVector(Vector.ofArray([-1.0, -1.0, 0.0, 1.0, 1.0, -1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 1.0]), 0, 3);
		final oldIndices = oldContext.createIndexBuffer(3);
		oldIndices.uploadFromVector(Vector.ofArray([0, 1, 2]), 0, 3);
		final oldProgram = new AGALMiniAssembler().assemble2(oldContext, 1, "mov op, va0", "mov oc, fc0");
		final textureHandle = @:privateAccess oldTexture.__glTexture;
		final vertexHandle = @:privateAccess oldVertices.__id;
		final indexHandle = @:privateAccess oldIndices.__id;
		final programHandle = @:privateAccess oldProgram.__glProgram;
		final loss:{loseContext:Void->Void, restoreContext:Void->Void} = gl.getExtension("WEBGL_lose_context");
		if (loss == null) throw "The WebGL context loss test requires WEBGL_lose_context.";
		var lost = false;
		layer.removeEventListener(Event.CONTEXT3D_CREATE, draw);
		Signals.connectSignal(cast window.onRenderContextLost, _ -> {
			if (window.context != null || layer.context3D != null || oldContext.driverInfo != driver + " (Disposed)")
				throw "The Stage3D context survived the loss notification.";
			lost = true;
			layer.requestContext3D();
			// Run a create notification as if its timer had been queued just before the loss.
			haxe.Timer.delay(() -> @:privateAccess layer.__dispatchCreate(), 1);
			haxe.Timer.delay(() -> loss.restoreContext(), 100);
		});
		layer.addEventListener(Event.CONTEXT3D_CREATE, _ -> {
			final context = layer.context3D;
			if (!lost || context == oldContext || context == null) throw "Stage3D did not create a new context after loss.";
			if (gl.isTexture(textureHandle) || gl.isBuffer(vertexHandle) || gl.isBuffer(indexHandle) || gl.isProgram(programHandle))
				throw "Resources from the lost context remained valid.";
			context.configureBackBuffer(8, 8, 0, false);
			context.clear(1, 0, 1, 1);
			final program = new AGALMiniAssembler().assemble2(context, 1, "mov op, va0", "mov oc, fc0");
			final indices = context.createIndexBuffer(3);
			indices.uploadFromVector(Vector.ofArray([0, 1, 2]), 0, 3);
			context.setProgram(program);
			context.setProgram(oldProgram);
			context.setVertexBufferAt(0, oldVertices);
			context.drawTriangles(oldIndices);
			context.drawTriangles(indices);
			if (gl.getError() != gl.NO_ERROR) throw "The recreated context tried to draw with resources from the lost context.";
			oldTexture.dispose();
			oldVertices.dispose();
			oldIndices.dispose();
			oldProgram.dispose();
			indices.dispose();
			program.dispose();
			context.present();
			layer.visible = true;
		});
		Signals.connectSignal(cast window.onRenderContextRestored, (restored:lime._internal.flight.HostRenderContext) -> {
			final context = layer.context3D;
			if (restored.webgl != gl || context == null || context == oldContext) throw "Render context restoration preceded Stage3D recreation.";
			renderConnection = Signals.connectSignalTracked(cast window.onRender, _ -> {
				Signals.disconnectSignalConnection(renderConnection);
				final pixel = new UInt8Array(4);
				gl.readPixels(Std.int(33 * window.scale), gl.drawingBufferHeight - Std.int(23 * window.scale) - 1, 1, 1, gl.RGBA,
					gl.UNSIGNED_BYTE, pixel);
				final presented = [pixel[0], pixel[1], pixel[2]];
				gl.readPixels(Std.int(70 * window.scale), gl.drawingBufferHeight - Std.int(50 * window.scale) - 1, 1, 1, gl.RGBA,
					gl.UNSIGNED_BYTE, pixel);
				final display = [pixel[0], pixel[1], pixel[2]];
				gl.readPixels(Std.int(13 * window.scale), gl.drawingBufferHeight - Std.int(89 * window.scale) - 1, 1, 1, gl.RGBA,
					gl.UNSIGNED_BYTE, pixel);
				final cached = [pixel[0], pixel[1], pixel[2]];
				if (presented[0] != 255 || presented[1] != 0 || presented[2] != 255 || display[0] != 0 || display[1] != 255 || display[2] != 0
					|| cached[0] != 255 || cached[1] != 255 || cached[2] != 0)
					throw 'After context restoration Stage3D produced $presented, the display list $display, and the bitmap $cached.';
				window.close();
				if (layer.context3D != null || context.driverInfo != driver + " (Disposed)")
					throw "Closing the window left the recreated context active.";
				reportPass();
			});
		});
		loss.loseContext();
	}
	#else
	private function checkLime(render:RenderContext):Void check(render.webgl);
	#end

	private function reportPass():Void
	{
		trace("Stage3D presented behind the display list");
		#if js
		js.Browser.document.body.setAttribute("data-stage3d-composition", "pass");
		#else
		Sys.exit(0);
		#end
	}
}
