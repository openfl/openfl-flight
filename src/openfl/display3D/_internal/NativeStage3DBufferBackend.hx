package openfl.display3D._internal;

#if (openfl_flight_native_host && (hl || cpp) && !lime)
/** Owns SDL GL attachments and provides the operations used by Stage3DBuffers. **/
@:noCompletion
class NativeStage3DBufferBackend
{
	private static inline var READ_FRAMEBUFFER = 0x8CA8;
	private static inline var DRAW_FRAMEBUFFER = 0x8CA9;
	private static inline var READ_FRAMEBUFFER_BINDING = 0x8CAA;
	private static inline var DRAW_FRAMEBUFFER_BINDING = 0x8CA6;
	private static inline var SCISSOR_TEST = 0x0C11;
	private static inline var COLOR_BUFFER_BIT = 0x4000;
	private static inline var NEAREST = 0x2600;

	private final gl:NativeStage3DGL;
	private var vertexArray:Int;

	public function new(gl:NativeStage3DGL)
	{
		this.gl = gl;
		gl.makeCurrent();
		vertexArray = gl.createVertexArray();
	}

	public function allocate(width:Int, height:Int, antiAlias:Int, depthStencil:Bool):NativeStage3DBufferTarget
	{
		if (width <= 0 || height <= 0) throw new haxe.Exception("Stage3D back buffers need positive dimensions.");
		final samples = Std.int(Math.max(0, Math.min(antiAlias, gl.getInteger(0x8D57)))); // MAX_SAMPLES
		final previousDraw = gl.getInteger(DRAW_FRAMEBUFFER_BINDING);
		final previousRenderbuffer = gl.getInteger(0x8CA7);
		var target:NativeStage3DBufferTarget;
		try
		{
			target = new NativeStage3DBufferTarget(gl, width, height, samples, depthStencil);
		}
		catch (error:Dynamic)
		{
			gl.bindFramebuffer(DRAW_FRAMEBUFFER, previousDraw);
			gl.bindRenderbuffer(0x8D41, previousRenderbuffer);
			throw error;
		}
		gl.bindFramebuffer(DRAW_FRAMEBUFFER, previousDraw);
		gl.bindRenderbuffer(0x8D41, previousRenderbuffer);
		return target;
	}

	public function draw(target:NativeStage3DBufferTarget, callback:Void->Void):Void
	{
		gl.makeCurrent();
		final viewport = gl.getViewport();
		final previousVertexArray = gl.getInteger(0x85B5);
		final previousArrayBuffer = gl.getInteger(0x8894);
		withFramebuffers(_ -> {
			gl.bindFramebuffer(DRAW_FRAMEBUFFER, target.framebuffer);
			gl.viewport(0, 0, target.width, target.height);
			gl.bindVertexArray(vertexArray);
			try
			{
				callback();
			}
			catch (error:Dynamic)
			{
				restoreDrawState(viewport, previousVertexArray, previousArrayBuffer);
				throw error;
			}
			restoreDrawState(viewport, previousVertexArray, previousArrayBuffer);
		});
	}

	public function resolve(target:NativeStage3DBufferTarget):Void
	{
		if (target.readFramebuffer == target.framebuffer) return;
		gl.makeCurrent();
		withFramebuffers(_ -> {
			blit(target.framebuffer, target.readFramebuffer, target.width, target.height, 0, 0, target.width, target.height);
		});
	}

	public function read(target:NativeStage3DBufferTarget, callback:Void->Void):Void
	{
		gl.makeCurrent();
		withFramebuffers(_ -> {
			gl.bindFramebuffer(READ_FRAMEBUFFER, target.readFramebuffer);
			callback();
		});
	}

	public function composite(target:NativeStage3DBufferTarget, x:Int, y:Int, width:Int, height:Int):Void
	{
		gl.makeCurrent();
		withFramebuffers(drawFramebuffer -> {
			blit(target.readFramebuffer, drawFramebuffer, target.width, target.height, x, y, x + width, y + height);
		});
	}

	public function release(target:NativeStage3DBufferTarget):Void
	{
		gl.makeCurrent();
		target.dispose();
	}

	public function dispose():Void
	{
		if (vertexArray == 0) return;
		gl.makeCurrent();
		gl.deleteVertexArray(vertexArray);
		vertexArray = 0;
	}

	private function restoreDrawState(viewport:Array<Int>, array:Int, buffer:Int):Void
	{
		gl.bindVertexArray(array);
		gl.bindBuffer(0x8892, buffer);
		gl.viewport(viewport[0], viewport[1], viewport[2], viewport[3]);
	}

	private function blit(source:Int, target:Int, sourceWidth:Int, sourceHeight:Int, left:Int, bottom:Int, right:Int, top:Int):Void
	{
		final scissored = gl.isEnabled(SCISSOR_TEST);
		if (scissored) gl.disable(SCISSOR_TEST);
		gl.bindFramebuffer(READ_FRAMEBUFFER, source);
		gl.bindFramebuffer(DRAW_FRAMEBUFFER, target);
		gl.blitFramebuffer(0, 0, sourceWidth, sourceHeight, left, bottom, right, top, COLOR_BUFFER_BIT, NEAREST);
		if (scissored) gl.enable(SCISSOR_TEST);
	}

	private function withFramebuffers(callback:Int->Void):Void
	{
		final previousRead = gl.getInteger(READ_FRAMEBUFFER_BINDING);
		final previousDraw = gl.getInteger(DRAW_FRAMEBUFFER_BINDING);
		try
		{
			callback(previousDraw);
		}
		catch (error:Dynamic)
		{
			restoreFramebuffers(previousRead, previousDraw);
			throw error;
		}
		restoreFramebuffers(previousRead, previousDraw);
	}

	private function restoreFramebuffers(read:Int, draw:Int):Void
	{
		gl.bindFramebuffer(READ_FRAMEBUFFER, read);
		gl.bindFramebuffer(DRAW_FRAMEBUFFER, draw);
	}
}

@:noCompletion
class NativeStage3DBufferTarget
{
	private static inline var DRAW_FRAMEBUFFER = 0x8CA9;
	private static inline var RENDERBUFFER = 0x8D41;
	private static inline var COLOR_ATTACHMENT = 0x8CE0;
	private static inline var DEPTH_STENCIL_ATTACHMENT = 0x821A;
	private static inline var RGBA8 = 0x8058;
	private static inline var DEPTH24_STENCIL8 = 0x88F0;
	private static inline var FRAMEBUFFER_COMPLETE = 0x8CD5;

	public final framebuffer:Int;
	public final width:Int;
	public final height:Int;
	public final sampleCount:Int;
	public final readFramebuffer:Int;
	private final gl:NativeStage3DGL;
	private var color:Int;
	private var depthStencil:Int;
	private var resolvedColor:Int;

	public function new(gl:NativeStage3DGL, width:Int, height:Int, samples:Int, enableDepthStencil:Bool)
	{
		this.gl = gl;
		this.width = width;
		this.height = height;
		this.sampleCount = samples;
		framebuffer = gl.createFramebuffer();
		readFramebuffer = samples == 0 ? framebuffer : gl.createFramebuffer();

		try
		{
			gl.bindFramebuffer(DRAW_FRAMEBUFFER, framebuffer);
			color = attach(COLOR_ATTACHMENT, RGBA8, width, height, samples);
			if (enableDepthStencil) depthStencil = attach(DEPTH_STENCIL_ATTACHMENT, DEPTH24_STENCIL8, width, height, samples);
			validate();

			if (readFramebuffer != framebuffer)
			{
				gl.bindFramebuffer(DRAW_FRAMEBUFFER, readFramebuffer);
				resolvedColor = attach(COLOR_ATTACHMENT, RGBA8, width, height, 0);
				validate();
			}
		}
		catch (error:Dynamic)
		{
			dispose();
			throw error;
		}
	}

	private function attach(attachment:Int, format:Int, width:Int, height:Int, samples:Int):Int
	{
		final buffer = gl.createRenderbuffer();
		gl.bindRenderbuffer(RENDERBUFFER, buffer);
		if (samples == 0) gl.renderbufferStorage(RENDERBUFFER, format, width, height);
		else gl.renderbufferStorageMultisample(RENDERBUFFER, samples, format, width, height);
		gl.framebufferRenderbuffer(DRAW_FRAMEBUFFER, attachment, RENDERBUFFER, buffer);
		return buffer;
	}

	private function validate():Void
	{
		if (gl.checkFramebufferStatus(DRAW_FRAMEBUFFER) != FRAMEBUFFER_COMPLETE)
			throw new haxe.Exception("Could not allocate a native Stage3D framebuffer.");
	}

	public function dispose():Void
	{
		if (readFramebuffer != framebuffer) gl.deleteFramebuffer(readFramebuffer);
		gl.deleteFramebuffer(framebuffer);
		if (color != 0) gl.deleteRenderbuffer(color);
		if (depthStencil != 0) gl.deleteRenderbuffer(depthStencil);
		if (resolvedColor != 0) gl.deleteRenderbuffer(resolvedColor);
	}
}
#end
