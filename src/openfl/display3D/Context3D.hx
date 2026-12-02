package openfl.display3D;

#if !flash
import openfl.Vector;
import openfl.display.BitmapData;
import openfl.display.Stage;
import openfl.display.Stage3D;
import openfl.display3D.textures.CubeTexture;
import openfl.display3D.textures.RectangleTexture;
import openfl.display3D.textures.Texture;
import openfl.display3D.textures.TextureBase;
import openfl.display3D.textures.VideoTexture;
import openfl.events.EventDispatcher;
import openfl.errors.Error;
#if lime
import openfl.errors.IllegalOperationError;
#end
import openfl.geom.Matrix3D;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.utils.ByteArray;
#if lime
import flight.types.GlRenderState;
import flight.types.GlRenderTarget;
import lime.graphics.WebGL2RenderContext;
import lime.graphics.WebGLRenderContext;
import lime.utils.Float32Array;
import openfl.display._internal.SamplerState;
import openfl.display3D._internal.Stage3DBuffers;
#end

/** Provides the Stage3D drawing context and its GPU resources. **/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.display3D.textures.CubeTexture)
@:access(openfl.display3D.textures.RectangleTexture)
@:access(openfl.display3D.textures.TextureBase)
@:access(openfl.display3D.textures.Texture)
@:access(openfl.display3D.textures.VideoTexture)
@:access(openfl.display.Stage3D)
@:access(openfl.display3D.IndexBuffer3D)
@:access(openfl.display3D.Program3D)
@:access(openfl.display3D.VertexBuffer3D)
@:final class Context3D extends EventDispatcher
{
	public static var supportsVideoTexture(default, null):Bool = #if (js && html5) true #else false #end;

	public var backBufferHeight(default, null):Int = 0;
	public var backBufferWidth(default, null):Int = 0;
	public var driverInfo(default, null):String = "OpenGL (Direct blitting)";
	public var enableErrorChecking(get, set):Bool;
	public var maxBackBufferHeight(default, null):Int;
	public var maxBackBufferWidth(default, null):Int;
	public var profile(default, null):Context3DProfile = STANDARD;
	public var totalGPUMemory(get, never):Int;

	@:noCompletion private var __enableErrorChecking:Bool;
	@:noCompletion private var __stage:Stage;
	@:noCompletion private var __stage3D:Stage3D;
	@SuppressWarnings("checkstyle:Dynamic") @:noCompletion private var gl:#if lime WebGLRenderContext #else Dynamic #end;

	#if lime
	@:noCompletion private var __limitedGLProfile:Bool;
	@:noCompletion private var __program:Program3D;
	private var __stageRenderState:GlRenderState;
	private var __stageGL2:WebGL2RenderContext;
	private var __stageBuffers:Stage3DBuffers;
	private var __stageBufferCleared:Bool;
	private var __stagePresentationScale:Float = 1;
	private var __stageSamples:Int;
	private var __colorMask:Array<Bool> = [true, true, true, true];
	private var __blendFactors:{source:Int, destination:Int};
	private var __cull:Context3DTriangleFace = NONE;
	private var __depthMask:Bool = true;
	private var __depthStencil:Bool;
	private var __depthMode:Context3DCompareMode = ALWAYS;
	private var __scissor:Rectangle;
	private var __stencilFront:StencilState;
	private var __stencilBack:StencilState;
	private var __stencilMode:Context3DCompareMode = ALWAYS;
	private var __stencilReference:UInt = 0;
	private var __stencilReadMask:UInt = 0xFF;
	private var __stencilWriteMask:UInt = 0xFF;
	private var __vertexRegisters:Array<Null<Float>> = [];
	private var __fragmentRegisters:Array<Null<Float>> = [];
	private var __textures:Array<TextureBase> = [];
	private var __samplerStates:Array<SamplerState> = [];
	private var __defaultSamplerState = new SamplerState();
	private var __vertices:Array<{buffer:VertexBuffer3D, offset:Int, format:Context3DVertexBufferFormat}> = [];

	private function __registers(programType:Context3DProgramType):Array<Null<Float>>
	{
		return programType == VERTEX ? __vertexRegisters : __fragmentRegisters;
	}

	@:noCompletion private function __attachGL(context:WebGLRenderContext, ?stageGL2:WebGL2RenderContext):Void
	{
		gl = context;
		__stageGL2 = stageGL2;
		__activeGL();
		var version:String = gl.getParameter(gl.VERSION);
		__limitedGLProfile = StringTools.contains(version, "WebGL") || StringTools.contains(version, "OpenGL ES");
		driverInfo = version + " (" + gl.getParameter(gl.RENDERER) + ")";
		var dimensions:Array<Int> = gl.getParameter(gl.MAX_VIEWPORT_DIMS);
		if (dimensions != null)
		{
			maxBackBufferWidth = dimensions[0];
			maxBackBufferHeight = dimensions[1];
		}
	}

	@:noCompletion private function __activeGL():WebGLRenderContext
	{
		#if !js
		// Stage3D calls can run outside the Lime render callback that selects this window.
		if (gl != null && __stage != null && __stage.window != null) @:privateAccess __stage.window.__backend.render();
		#end
		return gl;
	}

	@:noCompletion private function __frontBuffer():GlRenderTarget
	{
		return __stageBuffers == null ? null : __stageBuffers.front;
	}
	#end

	@:noCompletion private function new(stage:Dynamic, contextState:Dynamic = null, stage3D:Dynamic = null)
	{
		super();
		__stage = stage;
		__stage3D = stage3D;
		__enableErrorChecking = false;
		maxBackBufferHeight = 0;
		maxBackBufferWidth = 0;
	}

	public function clear(red:Float = 0, green:Float = 0, blue:Float = 0, alpha:Float = 1, depth:Float = 1, stencil:UInt = 0,
			mask:UInt = Context3DClearMask.ALL):Void
	{
		#if lime
		if (gl == null) return;
		__activeGL();
		if (__stageBuffers != null)
		{
			__stageBuffers.draw(function() __clearGL(red, green, blue, alpha, depth, stencil, mask));
			__stageBufferCleared = true;
		}
		else __clearGL(red, green, blue, alpha, depth, stencil, mask);
		#end
	}

	#if lime
	private function __clearGL(red:Float, green:Float, blue:Float, alpha:Float, depth:Float, stencil:UInt, mask:UInt):Void
	{
		var scissored = gl.isEnabled(gl.SCISSOR_TEST);
		if (scissored) gl.disable(gl.SCISSOR_TEST);
		var attachments = 0;
		if (mask & Context3DClearMask.COLOR != 0)
		{
			gl.colorMask(true, true, true, true);
			gl.clearColor(red, green, blue, alpha);
			attachments |= gl.COLOR_BUFFER_BIT;
		}
		if (mask & Context3DClearMask.DEPTH != 0)
		{
			gl.depthMask(true);
			gl.clearDepth(depth);
			attachments |= gl.DEPTH_BUFFER_BIT;
		}
		if (mask & Context3DClearMask.STENCIL != 0)
		{
			gl.stencilMask(0xFF);
			gl.clearStencil(stencil);
			attachments |= gl.STENCIL_BUFFER_BIT;
		}
		gl.clear(attachments);
		if (mask & Context3DClearMask.COLOR != 0) gl.colorMask(__colorMask[0], __colorMask[1], __colorMask[2], __colorMask[3]);
		if (mask & Context3DClearMask.DEPTH != 0) gl.depthMask(__depthStencil && __depthMask);
		if (mask & Context3DClearMask.STENCIL != 0) gl.stencilMask(__stencilWriteMask);
		if (scissored) gl.enable(gl.SCISSOR_TEST);
	}
	#end

	public function configureBackBuffer(width:Int, height:Int, antiAlias:Int, enableDepthAndStencil:Bool = true, wantsBestResolution:Bool = false,
			wantsBestResolutionOnBrowserZoom:Bool = false):Void
	{
		#if lime
		__activeGL();
		if (__stageRenderState != null)
		{
			#if !openfl_dpi_aware
			var scale = __stage.window.scale;
			__stagePresentationScale = wantsBestResolution ? 1 : scale;
			if (wantsBestResolution)
			{
				width = Std.int(width * scale);
				height = Std.int(height * scale);
			}
			#end
			if (width != backBufferWidth || height != backBufferHeight || antiAlias != __stageSamples || enableDepthAndStencil != __depthStencil)
			{
				var next = width > 0 && height > 0 ? new Stage3DBuffers(__stageRenderState, gl, __stageGL2, width, height, antiAlias, enableDepthAndStencil)
					: null;
				if (__stageBuffers != null) __stageBuffers.dispose();
				__stageBuffers = next;
				__stageBufferCleared = false;
				__stageSamples = antiAlias;
			}
		}
		__depthStencil = enableDepthAndStencil;
		if (gl != null && __stageRenderState == null)
		{
			gl.viewport(0, 0, width, height);
			__applyDepthStencil();
		}
		#end
		backBufferWidth = width;
		backBufferHeight = height;
	}

	#if lime
	private function __applyDepthStencil():Void
	{
		if (__depthStencil)
		{
			gl.enable(gl.DEPTH_TEST);
			gl.enable(gl.STENCIL_TEST);
		}
		else
		{
			gl.disable(gl.DEPTH_TEST);
			gl.disable(gl.STENCIL_TEST);
		}
		gl.depthMask(__depthStencil && __depthMask);
	}
	#end

	public function createCubeTexture(size:Int, format:Context3DTextureFormat, optimizeForRenderToTexture:Bool, streamingLevels:Int = 0):CubeTexture
	{
		return new CubeTexture(this, size, format, optimizeForRenderToTexture, streamingLevels);
	}

	public function createIndexBuffer(numIndices:Int, bufferUsage:Context3DBufferUsage = STATIC_DRAW):IndexBuffer3D
	{
		return new IndexBuffer3D(this, numIndices, bufferUsage);
	}

	public function createProgram(format:Context3DProgramFormat = AGAL):Program3D
	{
		return new Program3D(this, format);
	}

	public function createRectangleTexture(width:Int, height:Int, format:Context3DTextureFormat, optimizeForRenderToTexture:Bool):RectangleTexture
	{
		return new RectangleTexture(this, width, height, format, optimizeForRenderToTexture);
	}

	public function createTexture(width:Int, height:Int, format:Context3DTextureFormat, optimizeForRenderToTexture:Bool, streamingLevels:Int = 0):Texture
	{
		return new Texture(this, width, height, format, optimizeForRenderToTexture, streamingLevels);
	}

	public function createVertexBuffer(numVertices:Int, data32PerVertex:Int, bufferUsage:Context3DBufferUsage = STATIC_DRAW):VertexBuffer3D
	{
		return new VertexBuffer3D(this, numVertices, data32PerVertex, bufferUsage);
	}

	public function createVideoTexture():VideoTexture
	{
		#if !(js && html5)
		throw new Error("Video textures are not supported on this platform");
		#else
		return new VideoTexture(this);
		#end
	}

	public function dispose(recreate:Bool = true):Void
	{
		#if lime
		if (__stageBuffers != null)
		{
			__activeGL();
			__stageBuffers.dispose();
		}
		__stageBuffers = null;
		__stageRenderState = null;
		__stageGL2 = null;
		#end
		gl = null;
		if (!StringTools.endsWith(driverInfo, " (Disposed)")) driverInfo += " (Disposed)";
		if (__stage3D != null)
		{
			__stage3D.__indexBuffer = null;
			__stage3D.__vertexBuffer = null;
			__stage3D.context3D = null;
			__stage3D = null;
		}
		__stage = null;
	}

	public function drawToBitmapData(destination:BitmapData, srcRect:Rectangle = null, destPoint:Point = null):Void
	{
		// Flight audit — blocked on texture bridges: Flight exposes no public
		// render-target readback conversion into an OpenFL BitmapData.
	}

	public function drawTriangles(indexBuffer:IndexBuffer3D, firstIndex:Int = 0, numTriangles:Int = -1):Void
	{
		#if lime
		if (gl == null || indexBuffer == null || indexBuffer.__id == null) return;
		__activeGL();
		if (__stageBuffers != null) __stageBuffers.draw(function() {
			__applyStageState();
			__drawTrianglesGL(indexBuffer, firstIndex, numTriangles);
		});
		else __drawTrianglesGL(indexBuffer, firstIndex, numTriangles);
		#end
	}

	#if lime
	private function __drawTrianglesGL(indexBuffer:IndexBuffer3D, firstIndex:Int, numTriangles:Int):Void
	{
		__bindProgram();
		gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, indexBuffer.__id);
		var count = numTriangles == -1 ? indexBuffer.__numIndices : numTriangles * 3;
		if (__program != null) __program.__flushRegisters(__vertexRegisters, __fragmentRegisters);
		__flushTextures();
		gl.drawElements(gl.TRIANGLES, count, gl.UNSIGNED_SHORT, firstIndex * 2);
	}
	#end

	public function present():Void
	{
		#if lime
		__activeGL();
		if (__stageBuffers != null)
		{
			if (!__stageBufferCleared) clear(0, 0, 0, 0, 1, 0, Context3DClearMask.COLOR);
			__stageBuffers.present();
			__stageBufferCleared = false;
		}
		else if (gl != null) gl.flush();
		#end
	}

	public function setBlendFactors(sourceFactor:Context3DBlendFactor, destinationFactor:Context3DBlendFactor):Void
	{
		#if lime
		if (gl == null) return;
		var source = __getGLBlend(sourceFactor);
		var destination = __getGLBlend(destinationFactor);
		__blendFactors = {source: source, destination: destination};
		if (__stageRenderState != null) return;
		gl.enable(gl.BLEND);
		gl.blendFunc(source, destination);
		#end
	}

	public function setColorMask(red:Bool, green:Bool, blue:Bool, alpha:Bool):Void
	{
		#if lime
		__colorMask = [red, green, blue, alpha];
		if (gl != null && __stageRenderState == null) gl.colorMask(red, green, blue, alpha);
		#end
	}

	public function setCulling(triangleFaceToCull:Context3DTriangleFace):Void
	{
		#if lime
		__cull = triangleFaceToCull;
		if (gl != null && __stageRenderState == null) __applyCulling();
		#end
	}

	#if lime
	private function __applyCulling():Void
	{
		if (__cull == NONE) gl.disable(gl.CULL_FACE);
		else
		{
			gl.enable(gl.CULL_FACE);
			gl.cullFace(__getGLTriangleFace(__cull));
		}
	}
	#end

	public function setDepthTest(depthMask:Bool, passCompareMode:Context3DCompareMode):Void
	{
		#if lime
		__depthMask = depthMask;
		__depthMode = passCompareMode;
		if (gl == null || __stageRenderState != null) return;
		gl.depthMask(__depthStencil && depthMask);
		gl.depthFunc(__getGLCompareMode(passCompareMode));
		#end
	}

	public function setProgram(program:Program3D):Void
	{
		#if lime
		if (gl == null) return;
		__program = program;
		if (program != null && program.__format == AGAL)
		{
			for (slot in 0...program.__samplerStates.length)
			{
				var defaults = program.__samplerStates[slot];
				if (defaults == null || defaults.ignoreSampler) continue;
				var state = __samplerStates[slot];
				if (state == null) __samplerStates[slot] = defaults.clone();
				else state.copyFrom(defaults);
			}
		}
		if (__stageRenderState == null) __bindProgram();
		#end
	}

	#if lime
	private function __bindProgram():Void
	{
		var handle = __program == null ? null : __program.__glProgram;
		gl.useProgram(handle);
		if (handle == null || __program.__format != AGAL) return;
		var scale = gl.getUniformLocation(handle, "vcPositionScale");
		if (#if js scale != null #else scale >= 0 #end)
			gl.uniform4f(scale, 1, __stageBuffers == null ? 1 : -1, 1, 1);
	}
	#end

	public function setProgramConstantsFromByteArray(programType:Context3DProgramType, firstRegister:Int, numRegisters:Int, data:ByteArray,
			byteArrayOffset:UInt):Void
	{
		#if lime
		if (data == null || numRegisters == 0 || __program == null) return;
		if (numRegisters == -1) numRegisters = Std.int((data.length - byteArrayOffset) / 16);
		if (numRegisters <= 0) return;
		var values = Float32Array.fromBytes(data, byteArrayOffset, numRegisters * 4);
		var target = __registers(programType);
		for (i in 0...values.length) target[firstRegister * 4 + i] = values[i];
		#end
	}

	public function setProgramConstantsFromMatrix(programType:Context3DProgramType, firstRegister:Int, matrix:Matrix3D, transposedMatrix:Bool = false):Void
	{
		#if lime
		var source = matrix.rawData;
		var target = __registers(programType);
		for (i in 0...16)
			target[firstRegister * 4 + i] = source[transposedMatrix ? (i % 4) * 4 + (i >> 2) : i];
		#end
	}

	public function setProgramConstantsFromVector(programType:Context3DProgramType, firstRegister:Int, data:Vector<Float>, numRegisters:Int = -1):Void
	{
		#if lime
		if (numRegisters == -1) numRegisters = Std.int(data.length / 4);
		var target = __registers(programType);
		for (i in 0...(numRegisters * 4)) target[firstRegister * 4 + i] = data[i];
		#end
	}

	public function setRenderToBackBuffer():Void
	{
		// Flight audit — blocked on GL draw seam: Context3D has no public Flight
		// render-state/back-buffer binding bridge.
	}

	public function setRenderToTexture(texture:TextureBase, enableDepthAndStencil:Bool = false, antiAlias:Int = 0, surfaceSelector:Int = 0):Void
	{
		// Flight audit — blocked on texture bridges: Context3D textures are Flight
		// sampled textures, with no public conversion to a Flight render target.
	}

	public function setSamplerStateAt(sampler:Int, wrap:Context3DWrapMode, filter:Context3DTextureFilter, mipfilter:Context3DMipFilter):Void
	{
		#if lime
		if (sampler < 0) return;
		var state = __samplerStates[sampler];
		if (state == null) __samplerStates[sampler] = new SamplerState(wrap, filter, mipfilter);
		else
		{
			state.wrap = wrap;
			state.filter = filter;
			state.mipfilter = mipfilter;
		}
		#end
	}

	public function setScissorRectangle(rectangle:Rectangle):Void
	{
		#if lime
		__scissor = rectangle == null ? null : rectangle.clone();
		if (gl != null && __stageRenderState == null) __applyScissor();
		#end
	}

	#if lime
	private function __applyScissor():Void
	{
		if (__scissor == null) gl.disable(gl.SCISSOR_TEST);
		else
		{
			gl.enable(gl.SCISSOR_TEST);
			var y = __stageBuffers == null ? backBufferHeight - __scissor.bottom : __scissor.y;
			gl.scissor(Std.int(__scissor.x), Std.int(y), Std.int(__scissor.width), Std.int(__scissor.height));
		}
	}
	#end

	public function setStencilActions(triangleFace:Context3DTriangleFace = FRONT_AND_BACK, compareMode:Context3DCompareMode = ALWAYS,
			actionOnBothPass:Context3DStencilAction = KEEP, actionOnDepthFail:Context3DStencilAction = KEEP,
			actionOnDepthPassStencilFail:Context3DStencilAction = KEEP):Void
	{
		#if lime
		__stencilMode = compareMode;
		var state = {stencilFail: actionOnDepthPassStencilFail, depthFail: actionOnDepthFail, pass: actionOnBothPass};
		if (triangleFace == FRONT || triangleFace == FRONT_AND_BACK) __stencilFront = state;
		if (triangleFace == BACK || triangleFace == FRONT_AND_BACK) __stencilBack = state;
		if (gl == null || __stageRenderState != null) return;
		gl.stencilOpSeparate(__getGLTriangleFace(triangleFace), __getGLStencilAction(actionOnDepthPassStencilFail),
			__getGLStencilAction(actionOnDepthFail), __getGLStencilAction(actionOnBothPass));
		gl.stencilFunc(__getGLCompareMode(compareMode), __stencilReference, __stencilReadMask);
		#end
	}

	public function setStencilReferenceValue(referenceValue:UInt, readMask:UInt = 0xFF, writeMask:UInt = 0xFF):Void
	{
		#if lime
		__stencilReference = referenceValue;
		__stencilReadMask = readMask;
		__stencilWriteMask = writeMask;
		if (gl == null || __stageRenderState != null) return;
		gl.stencilMask(writeMask);
		gl.stencilFunc(__getGLCompareMode(__stencilMode), referenceValue, readMask);
		#end
	}

	public function setTextureAt(sampler:Int, texture:TextureBase):Void
	{
		#if lime
		if (sampler >= 0) __textures[sampler] = texture;
		#end
	}

	public function setVertexBufferAt(index:Int, buffer:VertexBuffer3D, bufferOffset:Int = 0, format:Context3DVertexBufferFormat = FLOAT_4):Void
	{
		#if lime
		if (gl == null || index < 0) return;
		if (__stageRenderState != null)
			__vertices[index] = {buffer: buffer, offset: bufferOffset, format: format};
		else __applyVertexBuffer(index, buffer, bufferOffset, format);
		#end
	}

	#if lime
	private function __applyVertexBuffer(index:Int, buffer:VertexBuffer3D, bufferOffset:Int, format:Context3DVertexBufferFormat):Void
	{
		if (buffer == null)
		{
			gl.disableVertexAttribArray(index);
			return;
		}

		var size = switch (format)
		{
			case FLOAT_1: 1;
			case FLOAT_2: 2;
			case FLOAT_3: 3;
			case FLOAT_4, BYTES_4: 4;
			default: throw new IllegalOperationError();
		};
		var packedBytes = format == BYTES_4;
		gl.bindBuffer(gl.ARRAY_BUFFER, buffer.__id);
		gl.enableVertexAttribArray(index);
		gl.vertexAttribPointer(index, size, packedBytes ? gl.UNSIGNED_BYTE : gl.FLOAT, packedBytes, buffer.__vertexSize * 4, bufferOffset * 4);
	}

	private function __applyStageState():Void
	{
		gl.colorMask(__colorMask[0], __colorMask[1], __colorMask[2], __colorMask[3]);
		if (__blendFactors == null) gl.disable(gl.BLEND);
		else
		{
			gl.enable(gl.BLEND);
			gl.blendEquation(gl.FUNC_ADD);
			gl.blendFunc(__blendFactors.source, __blendFactors.destination);
		}
		__applyDepthStencil();
		gl.depthFunc(__getGLCompareMode(__depthMode));
		gl.stencilMask(__stencilWriteMask);
		gl.stencilFunc(__getGLCompareMode(__stencilMode), __stencilReference, __stencilReadMask);
		__applyStencil(gl.FRONT, __stencilFront);
		__applyStencil(gl.BACK, __stencilBack);
		gl.frontFace(gl.CCW);
		__applyCulling();
		__applyScissor();
		for (index in 0...__vertices.length)
		{
			var binding = __vertices[index];
			if (binding != null) __applyVertexBuffer(index, binding.buffer, binding.offset, binding.format);
		}
	}

	private function __applyStencil(face:Int, state:StencilState):Void
	{
		if (state == null) gl.stencilOpSeparate(face, gl.KEEP, gl.KEEP, gl.KEEP);
		else gl.stencilOpSeparate(face, __getGLStencilAction(state.stencilFail), __getGLStencilAction(state.depthFail), __getGLStencilAction(state.pass));
	}

	private function __flushTextures():Void
	{
		if (__program == null || __program.__samplerUniforms.length == 0) return;
		var activeUnit:Int = gl.getParameter(gl.ACTIVE_TEXTURE);
		for (sampler in __program.__samplerUniforms)
		{
			var slot = sampler.slot;
			var texture = __textures[slot];
			gl.activeTexture(gl.TEXTURE0 + slot);
			gl.uniform1i(sampler.location, slot);
			if (texture == null || texture.__context != this || texture.__glTarget != sampler.target)
			{
				gl.bindTexture(sampler.target, null);
				continue;
			}
			var state = __samplerStates[slot];
			if (state == null) state = __defaultSamplerState;
			gl.bindTexture(sampler.target, texture.__glTexture);
			texture.__applySampler(state);
		}
		gl.activeTexture(activeUnit);
	}

	@:noCompletion private function __getGLBlend(blendFactor:Context3DBlendFactor):Int
	{
		switch (blendFactor)
		{
			case DESTINATION_ALPHA:
				return gl.DST_ALPHA;
			case DESTINATION_COLOR:
				return gl.DST_COLOR;
			case ONE:
				return gl.ONE;
			case ONE_MINUS_DESTINATION_ALPHA:
				return gl.ONE_MINUS_DST_ALPHA;
			case ONE_MINUS_DESTINATION_COLOR:
				return gl.ONE_MINUS_DST_COLOR;
			case ONE_MINUS_SOURCE_ALPHA:
				return gl.ONE_MINUS_SRC_ALPHA;
			case ONE_MINUS_SOURCE_COLOR:
				return gl.ONE_MINUS_SRC_COLOR;
			case SOURCE_ALPHA:
				return gl.SRC_ALPHA;
			case SOURCE_COLOR:
				return gl.SRC_COLOR;
			case ZERO:
				return gl.ZERO;
			default:
				throw new IllegalOperationError();
		}

		return 0;
	}

	@:noCompletion private function __getGLCompareMode(mode:Context3DCompareMode):Int
	{
		return switch (mode)
		{
			case ALWAYS: gl.ALWAYS;
			case EQUAL: gl.EQUAL;
			case GREATER: gl.GREATER;
			case GREATER_EQUAL: gl.GEQUAL;
			case LESS: gl.LESS;
			case LESS_EQUAL: gl.LEQUAL; // TODO : wrong value
			case NEVER: gl.NEVER;
			case NOT_EQUAL: gl.NOTEQUAL;
			default: gl.EQUAL;
		}
	}

	@:noCompletion private function __getGLStencilAction(action:Context3DStencilAction):Int
	{
		return switch (action)
		{
			case DECREMENT_SATURATE: gl.DECR;
			case DECREMENT_WRAP: gl.DECR_WRAP;
			case INCREMENT_SATURATE: gl.INCR;
			case INCREMENT_WRAP: gl.INCR_WRAP;
			case INVERT: gl.INVERT;
			case KEEP: gl.KEEP;
			case SET: gl.REPLACE;
			case ZERO: gl.ZERO;
			default: gl.KEEP;
		}
	}

	@:noCompletion private function __getGLTriangleFace(face:Context3DTriangleFace):Int
	{
		return switch (face)
		{
			case FRONT: gl.FRONT;
			case BACK: gl.BACK;
			case FRONT_AND_BACK: gl.FRONT_AND_BACK;
			case NONE: gl.NONE;
			default: gl.FRONT_AND_BACK;
		}
	}

	#end

	@:noCompletion private function get_enableErrorChecking():Bool
	{
		return __enableErrorChecking;
	}

	@:noCompletion private function set_enableErrorChecking(value:Bool):Bool
	{
		return __enableErrorChecking = value;
	}

	@:noCompletion private function get_totalGPUMemory():Int
	{
		return 0;
	}
}

#if lime
private typedef StencilState = {stencilFail:Context3DStencilAction, depthFail:Context3DStencilAction, pass:Context3DStencilAction};
#end
#else
typedef Context3D = flash.display3D.Context3D;
#end
