package openfl.display3D._internal;

#if (openfl_flight_native_host && (hl || cpp) && !lime)
/** Owns the two SDL GL Stage3D buffers and the multisample resolve surfaces. **/
@:noCompletion
class NativeStage3DBuffers
{
	private static inline var READ_FRAMEBUFFER = 0x8CA8;
	private static inline var DRAW_FRAMEBUFFER = 0x8CA9;
	private static inline var READ_FRAMEBUFFER_BINDING = 0x8CAA;
	private static inline var DRAW_FRAMEBUFFER_BINDING = 0x8CA6;
	private static inline var SCISSOR_TEST = 0x0C11;
	private static inline var COLOR_BUFFER_BIT = 0x4000;
	private static inline var NEAREST = 0x2600;

	public final width:Int;
	public final height:Int;
	public final samples:Int;
	private final gl:NativeStage3DGL;
	private var vertexArray:Int;
	private var back:Stage3DBufferTarget;
	private var spare:Stage3DBufferTarget;
	private var front:Stage3DBufferTarget;

	public function new(gl:NativeStage3DGL, width:Int, height:Int, samples:Int, depthStencil:Bool)
	{
		this.gl = gl;
		this.width = width;
		this.height = height;
		gl.makeCurrent();
		this.samples = Std.int(Math.max(0, Math.min(samples, gl.getInteger(0x8D57)))); // MAX_SAMPLES
		if (width <= 0 || height <= 0) throw new haxe.Exception("Stage3D back buffers need positive dimensions.");
		final previousRenderbuffer = gl.getInteger(0x8CA7);
		try
		{
			withFramebuffers((_, _) -> {
				back = new Stage3DBufferTarget(gl, width, height, this.samples, depthStencil);
				spare = new Stage3DBufferTarget(gl, width, height, this.samples, depthStencil);
				vertexArray = gl.createVertexArray();
			});
		}
		catch (error:Dynamic)
		{
			dispose();
			gl.bindRenderbuffer(0x8D41, previousRenderbuffer);
			throw error;
		}
		gl.bindRenderbuffer(0x8D41, previousRenderbuffer);
	}

	public function draw(callback:Void->Void):Void
	{
		gl.makeCurrent();
		final viewport = gl.getViewport();
		final previousVertexArray = gl.getInteger(0x85B5);
		final previousArrayBuffer = gl.getInteger(0x8894);
		withFramebuffers((_, _) -> {
			gl.bindFramebuffer(DRAW_FRAMEBUFFER, back.framebuffer);
			gl.viewport(0, 0, width, height);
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

	public function present():Void
	{
		gl.makeCurrent();
		withFramebuffers((_, _) -> resolveBack());
		front = back;
		back = spare;
		spare = front;
	}

	public function readBack(callback:Void->Void):Void
	{
		gl.makeCurrent();
		withFramebuffers((_, _) -> {
			resolveBack();
			gl.bindFramebuffer(READ_FRAMEBUFFER, back.readFramebuffer);
			callback();
		});
	}

	/** Composites in pixel coordinates relative to the active destination's lower-left corner. **/
	public function composite(x:Int, y:Int, width:Int, height:Int):Void
	{
		if (front == null || width <= 0 || height <= 0) return;
		gl.makeCurrent();
		withFramebuffers((_, drawFramebuffer) -> {
			blit(front.readFramebuffer, drawFramebuffer, x, y, x + width, y + height);
		});
	}

	public function dispose():Void
	{
		if (back == null && spare == null && vertexArray == 0) return;
		gl.makeCurrent();
		if (back != null) back.dispose();
		if (spare != null) spare.dispose();
		if (vertexArray != 0) gl.deleteVertexArray(vertexArray);
		front = null;
		back = null;
		spare = null;
		vertexArray = 0;
	}

	private function restoreDrawState(viewport:Array<Int>, array:Int, buffer:Int):Void
	{
		gl.bindVertexArray(array);
		gl.bindBuffer(0x8892, buffer);
		gl.viewport(viewport[0], viewport[1], viewport[2], viewport[3]);
	}

	private function resolveBack():Void
	{
		if (back.readFramebuffer != back.framebuffer) blit(back.framebuffer, back.readFramebuffer, 0, 0, width, height);
	}

	private function blit(source:Int, target:Int, left:Int, bottom:Int, right:Int, top:Int):Void
	{
		final scissored = gl.isEnabled(SCISSOR_TEST);
		if (scissored) gl.disable(SCISSOR_TEST);
		gl.bindFramebuffer(READ_FRAMEBUFFER, source);
		gl.bindFramebuffer(DRAW_FRAMEBUFFER, target);
		gl.blitFramebuffer(0, 0, width, height, left, bottom, right, top, COLOR_BUFFER_BIT, NEAREST);
		if (scissored) gl.enable(SCISSOR_TEST);
	}

	private function withFramebuffers(callback:(Int, Int)->Void):Void
	{
		final previousRead = gl.getInteger(READ_FRAMEBUFFER_BINDING);
		final previousDraw = gl.getInteger(DRAW_FRAMEBUFFER_BINDING);
		try
		{
			callback(previousRead, previousDraw);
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

private class Stage3DBufferTarget
{
	private static inline var DRAW_FRAMEBUFFER = 0x8CA9;
	private static inline var RENDERBUFFER = 0x8D41;
	private static inline var COLOR_ATTACHMENT = 0x8CE0;
	private static inline var DEPTH_STENCIL_ATTACHMENT = 0x821A;
	private static inline var RGBA8 = 0x8058;
	private static inline var DEPTH24_STENCIL8 = 0x88F0;
	private static inline var FRAMEBUFFER_COMPLETE = 0x8CD5;

	public final framebuffer:Int;
	public final readFramebuffer:Int;
	private final gl:NativeStage3DGL;
	private var color:Int;
	private var depthStencil:Int;
	private var resolvedColor:Int;

	public function new(gl:NativeStage3DGL, width:Int, height:Int, samples:Int, enableDepthStencil:Bool)
	{
		this.gl = gl;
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
