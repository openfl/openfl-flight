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
import openfl.events.Event;
import openfl.events.EventDispatcher;
import openfl.errors.Error;
#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
import openfl.errors.IllegalOperationError;
#end
import openfl.geom.Matrix3D;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.utils.ByteArray;
#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
#if openfl_flight_native_host
import openfl.display3D._internal.NativeStage3DBufferBackend.NativeStage3DBufferTarget as GlRenderTarget;
#elseif (js && flight_esm)
import flight.esm.types.render_gl.Types.GlRenderState;
import flight.esm.types.render_gl.Types.GlTextureRenderTarget as GlRenderTarget;
#else
import flight.types.GlRenderState;
import flight.types.GlRenderTarget;
#end
import openfl.display3D._internal.Stage3DGL;
import openfl.display3D._internal.Stage3DGL.GLContext;
import openfl.display3D._internal.Stage3DGL.GLContext2;
import openfl.display3D._internal.Stage3DGL.GLFramebuffer;
import openfl.display3D._internal.Stage3DGL.Float32Array;
import openfl.display3D._internal.Stage3DGL.Int32Array;
import openfl.display3D._internal.Stage3DGL.UInt8Array;
import openfl.display._internal.SamplerState;
import openfl.display3D._internal.Stage3DBuffers;
#end
#if (openfl_flight_desktop_stage3d_wgpu_target && openfl_flight_stage3d_wgpu_preview)
import openfl.display._internal.FlightDesktopFrame;
import openfl.display3D._internal.Stage3DWgpuContext;
#end
#if (openfl_flight_desktop_stage3d_wgpu_draw && openfl_flight_stage3d_wgpu_preview)
import openfl.display3D._internal.Stage3DWgpuDraw;
#end
#if (openfl_flight_desktop_stage3d_wgpu_state && openfl_flight_stage3d_wgpu_preview)
import openfl.display3D._internal.Stage3DWgpuTexture;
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
	private var __profileTextureLimit = 0;
	@SuppressWarnings("checkstyle:Dynamic") @:noCompletion private var gl:#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host) GLContext #else Dynamic #end;

	#if (openfl_flight_desktop_stage3d_wgpu_target && openfl_flight_stage3d_wgpu_preview)
	private var __wgpu:Stage3DWgpuContext;

	private function __attachWgpu(frame:FlightDesktopFrame):Void
	{
		__wgpu = new Stage3DWgpuContext(frame);
		maxBackBufferWidth = maxBackBufferHeight = __wgpu.maxSize;
		driverInfo = "WebGPU (Winit)";
	}
	#end

	#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
	private static var __driverInfo:String;
	@:noCompletion private var __limitedGLProfile:Bool;
	private var __gpuMemoryInfo:{GPU_MEMORY_INFO_CURRENT_AVAILABLE_VIDMEM_NVX:Int, GPU_MEMORY_INFO_DEDICATED_VIDMEM_NVX:Int};
	private var __anisotropy:{parameter:Int, maximum:Float};
	@:noCompletion private var __program:Program3D;
	#if !openfl_flight_native_host
	private var __stageRenderState:GlRenderState;
	#end
	private var __stageGL2:GLContext2;
	private var __stageBuffers:Stage3DBuffers;
	private var __ownedResources:haxe.ds.ObjectMap<Dynamic, Void->Void>;
	private var __stageBufferCleared:Bool;
	private var __stagePresentationScale:Float = 1;
	#if openfl_flight_web
	private var __webBackBuffer:{width:Int, height:Int, bestResolution:Bool, tracksZoom:Bool};
	private var __webBackBufferScale:Float = 1;
	#end
	#if !openfl_dpi_aware
	private var __backBufferWantsBestResolution:Bool = false;
	#end
	private var __stageSamples:Int;
	private var __renderTexture:TextureBase;
	private var __renderTextureDepthStencil:Bool;
	private var __renderTextureSide:Int;
	private var __colorMask:Array<Bool> = [true, true, true, true];
	private var __blendFactors:{source:Context3DBlendFactor, destination:Context3DBlendFactor};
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

	private function __ownResource(resource:Dynamic, dispose:Void->Void):Void
	{
		if (__ownedResources == null) __ownedResources = new haxe.ds.ObjectMap();
		__ownedResources.set(resource, dispose);
	}

	private function __forgetResource(resource:Dynamic):Void
	{
		__ownedResources?.remove(resource);
	}

	@:noCompletion private function __attachGL(context:GLContext, ?stageGL2:GLContext2):Void
	{
		gl = context;
		__stageGL2 = stageGL2;
		__activeGL();
		__gpuMemoryInfo = cast gl.getExtension("NVX_gpu_memory_info");
		var anisotropy = gl.getExtension("EXT_texture_filter_anisotropic");
		#if js
		if (anisotropy == null) anisotropy = gl.getExtension("MOZ_EXT_texture_filter_anisotropic");
		if (anisotropy == null) anisotropy = gl.getExtension("WEBKIT_EXT_texture_filter_anisotropic");
		#end
		__anisotropy = null;
		if (anisotropy != null)
		{
			final parameter:Int = anisotropy.TEXTURE_MAX_ANISOTROPY_EXT;
			final maximum:Float = #if openfl_flight_native_host gl.getFloat(anisotropy.MAX_TEXTURE_MAX_ANISOTROPY_EXT) #else
			gl.getParameter(anisotropy.MAX_TEXTURE_MAX_ANISOTROPY_EXT) #end;
			if (maximum >= 1) __anisotropy = {parameter: parameter, maximum: maximum};
		}
		var version:String = gl.getParameter(gl.VERSION);
		__limitedGLProfile = StringTools.contains(version, "WebGL") || StringTools.contains(version, "OpenGL ES");
		if (__driverInfo == null)
		{
			final vendor = gl.getParameter(gl.VENDOR);
			final renderer = gl.getParameter(gl.RENDERER);
			final glslVersion = gl.getParameter(gl.SHADING_LANGUAGE_VERSION);
			__driverInfo = 'OpenGL Vendor=$vendor Version=$version Renderer=$renderer GLSL=$glslVersion';
		}
		driverInfo = __driverInfo;
		var dimensions:Array<Int> = gl.getParameter(gl.MAX_VIEWPORT_DIMS);
		if (dimensions != null)
		{
			maxBackBufferWidth = dimensions[0];
			maxBackBufferHeight = dimensions[1];
		}
	}

	@:noCompletion private function __activeGL():GLContext
	{
		#if openfl_flight_native_host
		if (gl != null) gl.makeCurrent();
		#elseif !js
		// Stage3D calls can run outside the Lime render callback that selects this window.
		if (gl != null && __stage != null && __stage.window != null) @:privateAccess __stage.window.__backend.render();
		#end
		return gl;
	}

	private inline function __usesStageBuffers():Bool
	{
		return #if openfl_flight_native_host gl != null #else __stageRenderState != null #end;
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

	private function __chooseProfile(candidates:Array<Context3DProfile>, textureLimit:Int = 0):Bool
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (gl != null) textureLimit = __activeGL().getParameter(gl.MAX_TEXTURE_SIZE);
		#end
		final supported:Array<Context3DProfile> = [BASELINE_EXTENDED, BASELINE, BASELINE_CONSTRAINED];
		for (candidate in supported)
		{
			final limit = candidate == Context3DProfile.BASELINE_EXTENDED ? 4096 : 2048;
			if (textureLimit < limit || !candidates.contains(candidate)) continue;
			profile = candidate;
			__profileTextureLimit = limit;
			if (gl != null)
			{
				maxBackBufferWidth = Std.int(Math.min(maxBackBufferWidth, textureLimit));
				maxBackBufferHeight = Std.int(Math.min(maxBackBufferHeight, textureLimit));
			}
			return true;
		}
		return false;
	}

	public function clear(red:Float = 0, green:Float = 0, blue:Float = 0, alpha:Float = 1, depth:Float = 1, stencil:UInt = 0,
			mask:UInt = Context3DClearMask.ALL):Void
	{
		#if (openfl_flight_desktop_stage3d_wgpu_target && openfl_flight_stage3d_wgpu_preview)
		if (__wgpu != null)
		{
			#if openfl_flight_desktop_stage3d_wgpu_state
			final texture = __wgpuRenderTexture();
			__wgpu.clear(red, green, blue, alpha, depth, stencil, mask, texture?.renderLayer(__renderTextureSide, __renderTextureDepthStencil));
			if ((mask & Context3DClearMask.COLOR) != 0) texture?.markRendered();
			#else
			__wgpu.clear(red, green, blue, alpha, depth, stencil, mask & Context3DClearMask.COLOR);
			#end
			return;
		}
		#end
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (gl == null) return;
		__activeGL();
		__withDrawTarget(function() __clearGL(red, green, blue, alpha, depth, stencil, mask));
		if ((mask & Context3DClearMask.COLOR) != 0 && __renderTexture == null && __stageBuffers != null) __stageBufferCleared = true;
		#end
	}

	#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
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
		if (mask & Context3DClearMask.DEPTH != 0) gl.depthMask(__targetHasDepthStencil() && __depthMask);
		if (mask & Context3DClearMask.STENCIL != 0) gl.stencilMask(__stencilWriteMask);
		if (scissored) gl.enable(gl.SCISSOR_TEST);
	}
	#end

	public function configureBackBuffer(width:Int, height:Int, antiAlias:Int, enableDepthAndStencil:Bool = true, wantsBestResolution:Bool = false,
			wantsBestResolutionOnBrowserZoom:Bool = false):Void
	{
		__configureBackBuffer(width, height, antiAlias, enableDepthAndStencil, wantsBestResolution, wantsBestResolutionOnBrowserZoom, false);
	}

	private function __configureBackBuffer(width:Int, height:Int, antiAlias:Int, enableDepthAndStencil:Bool, wantsBestResolution:Bool,
			wantsBestResolutionOnBrowserZoom:Bool, fromBrowserZoom:Bool):Void
	{
		#if (openfl_flight_desktop_stage3d_wgpu_target && openfl_flight_stage3d_wgpu_preview)
		if (__wgpu != null)
		{
			#if !openfl_flight_desktop_stage3d_wgpu_state
			if (antiAlias != 0) throw new IllegalOperationError("The Winit Stage3D back buffer requires antiAlias to be zero.");
			#end
			#if !openfl_dpi_aware
			final scale = __stage.window.scale;
			if (wantsBestResolution)
			{
				width = Std.int(width * scale);
				height = Std.int(height * scale);
			}
			#end
			if (width > maxBackBufferWidth || height > maxBackBufferHeight) throw new Error("Bad Input Size");
			final presentationScale = #if openfl_dpi_aware 1.0 #else wantsBestResolution ? 1.0 : scale #end;
			if (width != backBufferWidth || height != backBufferHeight
				#if openfl_flight_desktop_stage3d_wgpu_state || antiAlias != __stageSamples || enableDepthAndStencil != __depthStencil #end)
				__wgpu.configure(width, height, presentationScale, antiAlias, enableDepthAndStencil);
			else __wgpu.setScale(presentationScale);
			__stageSamples = antiAlias;
			#if !openfl_dpi_aware
			__backBufferWantsBestResolution = wantsBestResolution;
			#end
			__depthStencil = enableDepthAndStencil;
			backBufferWidth = width;
			backBufferHeight = height;
			return;
		}
		#end
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		__activeGL();
		if (__usesStageBuffers())
		{
			#if openfl_flight_web
			final requested = {width: width, height: height, bestResolution: wantsBestResolution, tracksZoom: wantsBestResolutionOnBrowserZoom};
			var bufferScale = #if openfl_dpi_aware 1 #else wantsBestResolution ? __stage.window.scale : 1 #end;
			if (requested.tracksZoom)
			{
				final deviceScale = #if openfl_dpi_aware 1 #else wantsBestResolution ? __stage.contentsScaleFactor : 1 #end;
				bufferScale = deviceScale * __stage.browserZoomFactor;
			}
			if (fromBrowserZoom)
			{
				if (width > 0 && maxBackBufferWidth > 0) bufferScale = Math.min(bufferScale, maxBackBufferWidth / width);
				if (height > 0 && maxBackBufferHeight > 0) bufferScale = Math.min(bufferScale, maxBackBufferHeight / height);
			}
			width = Std.int(width * bufferScale);
			height = Std.int(height * bufferScale);
			#elseif !openfl_dpi_aware
			final scale = __stage.window.scale;
			if (wantsBestResolution)
			{
				width = Std.int(width * scale);
				height = Std.int(height * scale);
			}
			#end
			if ((maxBackBufferWidth > 0 && width > maxBackBufferWidth) || (maxBackBufferHeight > 0 && height > maxBackBufferHeight))
				throw new Error("Bad Input Size");
			if (width != backBufferWidth || height != backBufferHeight || antiAlias != __stageSamples || enableDepthAndStencil != __depthStencil)
			{
				var next = width > 0 && height > 0 ? new Stage3DBuffers(#if !openfl_flight_native_host __stageRenderState, #end gl,
					#if !openfl_flight_native_host __stageGL2, #end width, height, antiAlias, enableDepthAndStencil)
					: null;
				if (__stageBuffers != null) __stageBuffers.dispose();
				__stageBuffers = next;
				__stageBufferCleared = false;
				__stageSamples = antiAlias;
			}
			#if openfl_flight_web
			__webBackBuffer = requested;
			__webBackBufferScale = bufferScale;
			#if !openfl_dpi_aware
			__stagePresentationScale = __stage.window.scale / bufferScale;
			#end
			#elseif !openfl_dpi_aware
			__stagePresentationScale = wantsBestResolution ? 1 : scale;
			#end
		}
		#if !openfl_dpi_aware
		__backBufferWantsBestResolution = wantsBestResolution;
		#end
		__depthStencil = enableDepthAndStencil;
		if (gl != null && !__usesStageBuffers())
		{
			gl.viewport(0, 0, width, height);
			__applyDepthStencil(__depthStencil);
		}
		#end
		backBufferWidth = width;
		backBufferHeight = height;
	}

	#if openfl_flight_web
	private function __onBrowserZoom():Void
	{
		final requested = __webBackBuffer;
		if (requested == null || gl == null) return;
		if (requested.tracksZoom)
			__configureBackBuffer(requested.width, requested.height, __stageSamples, __depthStencil, requested.bestResolution, true, true);
		#if !openfl_dpi_aware
		else __stagePresentationScale = __stage.window.scale / __webBackBufferScale;
		#end
	}
	#end

	#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
	private function __applyDepthStencil(enabled:Bool):Void
	{
		if (enabled)
		{
			gl.enable(gl.DEPTH_TEST);
			gl.enable(gl.STENCIL_TEST);
		}
		else
		{
			gl.disable(gl.DEPTH_TEST);
			gl.disable(gl.STENCIL_TEST);
		}
		gl.depthMask(enabled && __depthMask);
	}
	#end

	public function createCubeTexture(size:Int, format:Context3DTextureFormat, optimizeForRenderToTexture:Bool, streamingLevels:Int = 0):CubeTexture
	{
		if (__profileTextureLimit != 0) __checkTextureSize(size, size, 1024);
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
		if (__profileTextureLimit != 0)
		{
			if (profile == Context3DProfile.BASELINE_CONSTRAINED) throw new Error("Rectangular textures require the baseline profile or above.");
			__checkTextureSize(width, height, __profileTextureLimit);
		}
		return new RectangleTexture(this, width, height, format, optimizeForRenderToTexture);
	}

	public function createTexture(width:Int, height:Int, format:Context3DTextureFormat, optimizeForRenderToTexture:Bool, streamingLevels:Int = 0):Texture
	{
		if (__profileTextureLimit != 0) __checkTextureSize(width, height, __profileTextureLimit);
		return new Texture(this, width, height, format, optimizeForRenderToTexture, streamingLevels);
	}

	private static function __checkTextureSize(width:Int, height:Int, limit:Int):Void
	{
		if (width <= 0 || height <= 0) throw new openfl.errors.ArgumentError("Texture Size Is Zero");
		if (width > limit || height > limit) throw new openfl.errors.ArgumentError("Texture Too Big");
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
		final layer = __stage3D;
		__dispose(false);
		if (recreate && layer != null && layer.hasEventListener(Event.CONTEXT3D_CREATE)) layer.requestContext3D(AUTO, profile);
	}

	@:noCompletion private function __dispose(contextLost:Bool):Void
	{
		var disposalError:Dynamic = null;
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		final resources = __ownedResources;
		__ownedResources = null;
		if ((!contextLost && gl != null) #if (openfl_flight_desktop_stage3d_wgpu_target && openfl_flight_stage3d_wgpu_preview) || __wgpu != null #end)
		{
			if (__stageBuffers != null)
			{
				try
				{
					__activeGL();
					__stageBuffers.dispose();
				}
				catch (error:Dynamic) disposalError = error;
			}
			if (resources != null)
			{
				for (dispose in resources)
				{
					try dispose() catch (error:Dynamic)
					{
						if (disposalError == null) disposalError = error;
					}
				}
			}
		}
		__stageBuffers = null;
		#if !openfl_flight_native_host
		__stageRenderState = null;
		#end
		__stageGL2 = null;
		__renderTexture = null;
		__program = null;
		__textures.resize(0);
		__vertices.resize(0);
		#end
		#if (openfl_flight_desktop_stage3d_wgpu_target && openfl_flight_stage3d_wgpu_preview)
		__wgpu?.close();
		__wgpu = null;
		#end
		gl = null;
		driverInfo += " (Disposed)";
		if (__stage3D != null)
		{
			__stage3D.__indexBuffer = null;
			__stage3D.__vertexBuffer = null;
			__stage3D.context3D = null;
			__stage3D = null;
		}
		__stage = null;
		if (disposalError != null) throw disposalError;
	}

	public function drawToBitmapData(destination:BitmapData, srcRect:Rectangle = null, destPoint:Point = null):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (destination == null || (gl == null #if (openfl_flight_desktop_stage3d_wgpu_target && openfl_flight_stage3d_wgpu_preview) && __wgpu == null #end))
			return;
		var bitmap = @:privateAccess destination.__flightBitmap;
		if (bitmap == null) return;

		var sourceX = srcRect == null ? 0 : Std.int(srcRect.x);
		var sourceY = srcRect == null ? 0 : Std.int(srcRect.y);
		var destX = destPoint == null ? 0 : Std.int(destPoint.x);
		var destY = destPoint == null ? 0 : Std.int(destPoint.y);
		var sourceWidth = srcRect == null ? backBufferWidth : Std.int(srcRect.width);
		var sourceHeight = srcRect == null ? backBufferHeight : Std.int(srcRect.height);
		var clipX = Std.int(Math.max(0, Math.max(-sourceX, -destX)));
		var clipY = Std.int(Math.max(0, Math.max(-sourceY, -destY)));
		var width = Std.int(Math.min(sourceWidth, Math.min(backBufferWidth - sourceX, destination.width - destX))) - clipX;
		var height = Std.int(Math.min(sourceHeight, Math.min(backBufferHeight - sourceY, destination.height - destY))) - clipY;
		if (width <= 0 || height <= 0) return;

		#if (openfl_flight_desktop_stage3d_wgpu_target && openfl_flight_stage3d_wgpu_preview)
		if (__wgpu != null)
		{
			final rgba = __wgpu.readRegion(sourceX + clipX, sourceY + clipY, width, height);
			if (rgba != null)
				Stage3DGL.writeBitmapPixels(bitmap, UInt8Array.fromBytes(rgba), new Rectangle(destX + clipX, destY + clipY, width, height),
					false, !destination.transparent);
			return;
		}
		#end
		__activeGL();
		var pixels = new UInt8Array(width * height * 4);
		var rowsReversed = __stageBuffers == null;
		var y = rowsReversed ? backBufferHeight - sourceY - clipY - height : sourceY + clipY;
		var read = function() Stage3DGL.readPixels(gl, sourceX + clipX, y, width, height, pixels);
		if (__stageBuffers == null) read();
		else __stageBuffers.readBack(read);

		Stage3DGL.writeBitmapPixels(bitmap, pixels, new Rectangle(destX + clipX, destY + clipY, width, height), rowsReversed, !destination.transparent);
		#end
	}

	public function drawTriangles(indexBuffer:IndexBuffer3D, firstIndex:Int = 0, numTriangles:Int = -1):Void
	{
		#if (openfl_flight_desktop_stage3d_wgpu_draw && openfl_flight_stage3d_wgpu_preview)
		if (__wgpu != null)
		{
			__drawWgpuTriangles(indexBuffer, firstIndex, numTriangles);
			return;
		}
		#end
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (gl == null || indexBuffer == null || indexBuffer.__id == null || indexBuffer.__context.gl == null) return;
		if (__program != null && (__program.__glProgram == null || __program.__context.gl == null)) return;
		__activeGL();
		__withDrawTarget(function():Void {
			if (__stageBuffers != null) __applyStageState();
			__drawTrianglesGL(indexBuffer, firstIndex, numTriangles);
		});
		#end
	}

	#if (openfl_flight_desktop_stage3d_wgpu_draw && openfl_flight_stage3d_wgpu_preview)
	private function __drawWgpuTriangles(indexBuffer:IndexBuffer3D, firstIndex:Int, numTriangles:Int):Void
	{
		final program = __program?.__wgpuProgram;
		if (program == null || indexBuffer?.__wgpuBuffer == null || numTriangles == 0) return;
		if (indexBuffer.__context != this) throw new IllegalOperationError("The Winit Stage3D index buffer belongs to another context.");
		final count = numTriangles == -1 ? indexBuffer.__numIndices : numTriangles * 3;
		final draw = new Stage3DWgpuDraw(indexBuffer.__wgpuBuffer, firstIndex, count);
		try
		{
			#if openfl_flight_desktop_stage3d_wgpu_state
			final target = __wgpuRenderTexture();
			draw.setState(this);
			#end
			for (index in program.attributes)
			{
				final binding = __vertices[index];
				final buffer = binding?.buffer;
				if (buffer?.__context != this || buffer.__wgpuBuffer == null)
					throw new IllegalOperationError('Invalid Winit Stage3D vertex buffer at $index.');
				draw.setVertex(buffer.__wgpuBuffer, index, binding.offset, buffer.__vertexSize, binding.format);
			}
			for (binding in program.textures)
			{
				final index = binding.slot;
				final texture = __textures[index];
				#if openfl_flight_desktop_stage3d_wgpu_texture_levels
				final resource = texture?.__context == this && !binding.companion ? texture.__wgpuTexture : null;
				final sampled = resource != null && resource.cube == binding.cube ? resource : __wgpu.emptyTexture(binding.cube);
				draw.setTexture(sampled, __samplerStates[index] ?? __defaultSamplerState);
				#else
				if (texture?.__context != this || texture.__wgpuTexture == null)
					throw new IllegalOperationError('Invalid Winit Stage3D texture at $index.');
				draw.setTexture(texture.__wgpuTexture, __samplerStates[index] ?? __defaultSamplerState);
				#end
			}
			#if openfl_flight_desktop_stage3d_wgpu_state
			__wgpu.submit(draw, program, __vertexRegisters, __fragmentRegisters, __blendFactors,
				target?.renderLayer(__renderTextureSide, __renderTextureDepthStencil));
			target?.markRendered();
			#else
			__wgpu.submit(draw, program, __vertexRegisters, __fragmentRegisters, __blendFactors);
			#end
		}
		catch (error:Dynamic)
		{
			draw.close();
			throw error;
		}
		draw.close();
	}
	#end

	#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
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
		#if (openfl_flight_desktop_stage3d_wgpu_target && openfl_flight_stage3d_wgpu_preview)
		if (__wgpu != null)
		{
			__wgpu.present();
			return;
		}
		#end
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		__activeGL();
		setRenderToBackBuffer();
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
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (gl == null #if (openfl_flight_desktop_stage3d_wgpu_draw && openfl_flight_stage3d_wgpu_preview) && __wgpu == null #end) return;
		__blendFactors = {source: sourceFactor, destination: destinationFactor};
		if (gl != null && !__usesStageBuffers()) __applyBlendFactors();
		#end
	}

	public function setColorMask(red:Bool, green:Bool, blue:Bool, alpha:Bool):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		__colorMask = [red, green, blue, alpha];
		if (gl != null && !__usesStageBuffers()) gl.colorMask(red, green, blue, alpha);
		#end
	}

	public function setCulling(triangleFaceToCull:Context3DTriangleFace):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		__cull = triangleFaceToCull;
		if (gl != null && !__usesStageBuffers()) __applyCulling();
		#end
	}

	#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
	private function __applyBlendFactors():Void
	{
		if (__blendFactors == null)
		{
			gl.disable(gl.BLEND);
			return;
		}
		var source = __getGLBlend(__blendFactors.source);
		var destination = __getGLBlend(__blendFactors.destination);
		gl.enable(gl.BLEND);
		gl.blendEquation(gl.FUNC_ADD);
		gl.blendFunc(source, destination);
	}

	private function __applyCulling():Void
	{
		if (__cull == NONE) gl.disable(gl.CULL_FACE);
		else
		{
			var face = switch (__cull)
			{
				case FRONT: gl.FRONT;
				case BACK: gl.BACK;
				case FRONT_AND_BACK: gl.FRONT_AND_BACK;
				default: throw new IllegalOperationError();
			}
			gl.enable(gl.CULL_FACE);
			gl.cullFace(face);
		}
	}
	#end

	public function setDepthTest(depthMask:Bool, passCompareMode:Context3DCompareMode):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		__depthMask = depthMask;
		__depthMode = passCompareMode;
		if (gl == null || __usesStageBuffers()) return;
		gl.depthMask(__depthStencil && depthMask);
		gl.depthFunc(__getGLCompareMode(passCompareMode));
		#end
	}

	public function setProgram(program:Program3D):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		#if (openfl_flight_desktop_stage3d_wgpu_draw && openfl_flight_stage3d_wgpu_preview)
		if (__wgpu != null)
		{
			if (program != null && program.__context != this) throw new IllegalOperationError("The Winit Stage3D program belongs to another context.");
		}
		else
		#end
		if (gl == null || (program != null && program.__context.gl == null)) return;
		__program = program;
		if (program != null && program.__format == AGAL)
		{
			final samplers = #if (openfl_flight_desktop_stage3d_wgpu_draw && openfl_flight_stage3d_wgpu_preview)
				__wgpu == null ? program.__samplerStates : program.__wgpuProgram?.samplerStates ?? [];
			#else
				program.__samplerStates;
			#end
			for (slot in 0...samplers.length)
			{
				var defaults = samplers[slot];
				if (defaults == null || defaults.ignoreSampler) continue;
				var state = __samplerStates[slot];
				if (state == null) __samplerStates[slot] = defaults.clone();
				else state.copyFrom(defaults);
			}
		}
		if (gl != null && !__usesStageBuffers()) __bindProgram();
		#end
	}

	#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
	private function __bindProgram():Void
	{
		var handle = __program == null ? null : __program.__glProgram;
		gl.useProgram(handle);
		if (handle == null || __program.__format != AGAL) return;
		var scale = gl.getUniformLocation(handle, "vcPositionScale");
		if (#if js scale != null #else scale >= 0 #end)
			gl.uniform4f(scale, 1, __stageBuffers == null && __renderTexture == null ? 1 : -1, 1, 1);
	}
	#end

	public function setProgramConstantsFromByteArray(programType:Context3DProgramType, firstRegister:Int, numRegisters:Int, data:ByteArray,
			byteArrayOffset:UInt):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (__program != null && __program.__format == GLSL) return;
		if (data == null || numRegisters == 0 || __program == null) return;
		// OpenFL 9.5.2 computes the inferred count from words and rounds the read offset down to a word.
		var words = data.length >> 2;
		if (numRegisters == -1) numRegisters = words - byteArrayOffset;
		final maxRegisters = 128;
		if (numRegisters <= 0 || firstRegister < 0 || firstRegister >= maxRegisters) return;
		var offset = Std.int(byteArrayOffset / 4);
		var count = Std.int(Math.min(numRegisters, maxRegisters - firstRegister)) * 4;
		var copied = Std.int(Math.min(count, words - offset));
		var values = copied > 0 ? Stage3DGL.floatsFromBytes(data, offset * 4, copied) : null;
		var target = __registers(programType);
		// A partial upload still overwrites the requested registers. Read only from the byte view.
		for (i in 0...count) target[firstRegister * 4 + i] = i < copied ? values[i] : Math.NaN;
		#end
	}

	public function setProgramConstantsFromMatrix(programType:Context3DProgramType, firstRegister:Int, matrix:Matrix3D, transposedMatrix:Bool = false):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		var source = matrix.rawData;
		if (__program != null && __program.__format == GLSL)
		{
			#if (openfl_flight_desktop_stage3d_wgpu_glsl && openfl_flight_stage3d_wgpu_preview)
			if (__wgpu != null)
			{
				__program.__wgpuProgram?.setMatrix(firstRegister, source, transposedMatrix);
				return;
			}
			#end
			if (gl != null && __program.__glProgram != null)
			{
				__activeGL();
				__bindProgram();
				#if openfl_flight_native_host
				final values = haxe.io.Bytes.alloc(64);
				for (index in 0...16) values.setFloat(index * 4, source[transposedMatrix ? (index % 4) * 4 + (index >> 2) : index]);
				#else
				final values = new Float32Array(16);
				for (index in 0...16) values[index] = source[transposedMatrix ? (index % 4) * 4 + (index >> 2) : index];
				#end
				gl.uniformMatrix4fv(cast firstRegister, false, values);
			}
			return;
		}
		var target = __registers(programType);
		for (i in 0...16)
			target[firstRegister * 4 + i] = source[transposedMatrix ? (i % 4) * 4 + (i >> 2) : i];
		#end
	}

	public function setProgramConstantsFromVector(programType:Context3DProgramType, firstRegister:Int, data:Vector<Float>, numRegisters:Int = -1):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (__program != null && __program.__format == GLSL) return;
		if (numRegisters == -1) numRegisters = Std.int(data.length / 4);
		var target = __registers(programType);
		for (i in 0...(numRegisters * 4)) target[firstRegister * 4 + i] = data[i];
		#end
	}

	public function setRenderToBackBuffer():Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		__renderTexture = null;
		#end
	}

	public function setRenderToTexture(texture:TextureBase, enableDepthAndStencil:Bool = false, antiAlias:Int = 0, surfaceSelector:Int = 0):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		#if (openfl_flight_desktop_stage3d_wgpu_state && openfl_flight_stage3d_wgpu_preview)
		if (__wgpu != null)
		{
			if (texture == null)
			{
				setRenderToBackBuffer();
				return;
			}
			final resource = texture.__wgpuTexture;
			if (texture.__context != this || resource == null || !resource.renderable()) throw new openfl.errors.ArgumentError("Invalid render texture");
			if (surfaceSelector < 0 || surfaceSelector > (resource.cube ? 5 : 0)) throw new openfl.errors.ArgumentError("Invalid texture surface");
			__renderTexture = texture;
			__renderTextureDepthStencil = enableDepthAndStencil;
			__renderTextureSide = surfaceSelector;
			return;
		}
		#end
		if (gl == null) return;
		if (texture == null)
		{
			setRenderToBackBuffer();
			return;
		}
		if (texture.__context != this || texture.__glTexture == null || texture.__compressed || (texture is VideoTexture))
			throw new openfl.errors.ArgumentError("Invalid render texture");
		var maxSide = texture.__glTarget == gl.TEXTURE_CUBE_MAP ? 5 : 0;
		if (surfaceSelector < 0 || surfaceSelector > maxSide) throw new openfl.errors.ArgumentError("Invalid texture surface");
		__renderTexture = texture;
		__renderTextureDepthStencil = enableDepthAndStencil;
		__renderTextureSide = surfaceSelector;
		#end
	}

	#if (openfl_flight_desktop_stage3d_wgpu_state && openfl_flight_stage3d_wgpu_preview)
	private function __wgpuRenderTexture():Stage3DWgpuTexture
	{
		if (__renderTexture == null) return null;
		final texture = __renderTexture.__wgpuTexture;
		if (texture == null || !texture.renderable()) throw new Error("The render texture has no renderable storage.");
		return texture;
	}
	#end

	public function setSamplerStateAt(sampler:Int, wrap:Context3DWrapMode, filter:Context3DTextureFilter, mipfilter:Context3DMipFilter):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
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
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		__scissor = rectangle == null ? null : rectangle.clone();
		if (gl != null && !__usesStageBuffers()) __applyScissor(false);
		#end
	}

	#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
	private function __applyScissor(offscreen:Bool):Void
	{
		if (__scissor == null) gl.disable(gl.SCISSOR_TEST);
		else
		{
			gl.enable(gl.SCISSOR_TEST);
			final scale = #if openfl_dpi_aware 1 #elseif openfl_flight_web __webBackBufferScale #else
			__backBufferWantsBestResolution && __stage != null && __stage.window != null ? __stage.window.scale : 1 #end;
			final x = Std.int(__scissor.x * scale);
			final y = Std.int(__scissor.y * scale);
			final width = Std.int(__scissor.width * scale);
			final height = Std.int(__scissor.height * scale);
			gl.scissor(x, offscreen ? y : backBufferHeight - y - height, width, height);
		}
	}
	#end

	public function setStencilActions(triangleFace:Context3DTriangleFace = FRONT_AND_BACK, compareMode:Context3DCompareMode = ALWAYS,
			actionOnBothPass:Context3DStencilAction = KEEP, actionOnDepthFail:Context3DStencilAction = KEEP,
			actionOnDepthPassStencilFail:Context3DStencilAction = KEEP):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		__stencilMode = compareMode;
		var state = {stencilFail: actionOnDepthPassStencilFail, depthFail: actionOnDepthFail, pass: actionOnBothPass};
		if (triangleFace == FRONT || triangleFace == FRONT_AND_BACK) __stencilFront = state;
		if (triangleFace == BACK || triangleFace == FRONT_AND_BACK) __stencilBack = state;
		if (gl == null || __usesStageBuffers()) return;
		gl.stencilOpSeparate(__getGLTriangleFace(triangleFace), __getGLStencilAction(actionOnDepthPassStencilFail),
			__getGLStencilAction(actionOnDepthFail), __getGLStencilAction(actionOnBothPass));
		gl.stencilFunc(__getGLCompareMode(compareMode, true), __stencilReference, __stencilReadMask);
		#end
	}

	public function setStencilReferenceValue(referenceValue:UInt, readMask:UInt = 0xFF, writeMask:UInt = 0xFF):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		__stencilReference = referenceValue;
		__stencilReadMask = readMask;
		__stencilWriteMask = writeMask;
		if (gl == null || __usesStageBuffers()) return;
		gl.stencilMask(writeMask);
		gl.stencilFunc(__getGLCompareMode(__stencilMode, true), referenceValue, readMask);
		#end
	}

	public function setTextureAt(sampler:Int, texture:TextureBase):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (sampler >= 0) __textures[sampler] = texture;
		#end
	}

	public function setVertexBufferAt(index:Int, buffer:VertexBuffer3D, bufferOffset:Int = 0, format:Context3DVertexBufferFormat = FLOAT_4):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		#if (openfl_flight_desktop_stage3d_wgpu_draw && openfl_flight_stage3d_wgpu_preview)
		if (__wgpu != null)
		{
			if (index >= 0) __vertices[index] = {buffer: buffer, offset: bufferOffset, format: format};
			return;
		}
		#end
		if (gl == null || index < 0) return;
		if (__usesStageBuffers())
			__vertices[index] = {buffer: buffer, offset: bufferOffset, format: format};
		else __applyVertexBuffer(index, buffer, bufferOffset, format);
		#end
	}

	#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
	private function __applyVertexBuffer(index:Int, buffer:VertexBuffer3D, bufferOffset:Int, format:Context3DVertexBufferFormat):Void
	{
		if (buffer == null || buffer.__id == null || buffer.__context.gl == null)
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
		__applyBlendFactors();
		__applyDepthStencil(__targetHasDepthStencil());
		gl.depthFunc(__getGLCompareMode(__depthMode));
		gl.stencilMask(__stencilWriteMask);
		gl.stencilFunc(__getGLCompareMode(__stencilMode, true), __stencilReference, __stencilReadMask);
		__applyStencil(gl.FRONT, __stencilFront);
		__applyStencil(gl.BACK, __stencilBack);
		gl.frontFace(gl.CCW);
		__applyCulling();
		__applyScissor(true);
		for (index in 0...__vertices.length)
		{
			var binding = __vertices[index];
			if (binding != null) __applyVertexBuffer(index, binding.buffer, binding.offset, binding.format);
		}
	}

	private function __targetHasDepthStencil():Bool
	{
		return __renderTexture == null ? __depthStencil : __renderTextureDepthStencil;
	}

	private function __withDrawTarget(draw:Void->Void):Void
	{
		var texture = __renderTexture;
		if (texture == null)
		{
			if (__stageBuffers == null) draw();
			else __stageBuffers.draw(draw);
			return;
		}
		if (texture.__glTexture == null) throw new Error("The render texture has been disposed");
		var drawTexture = function():Void {
			texture.__bindFramebuffer(__renderTextureDepthStencil, __renderTextureSide);
			gl.viewport(0, 0, texture.__width, texture.__height);
			if (__stageBuffers == null)
			{
				__applyDepthStencil(__renderTextureDepthStencil);
				__applyScissor(true);
			}
			draw();
			texture.__generatedMipmaps = false;
		};
		if (__stageBuffers != null)
		{
			__stageBuffers.draw(drawTexture);
			return;
		}
		var framebuffer:GLFramebuffer = gl.getParameter(gl.FRAMEBUFFER_BINDING);
		var viewport:Int32Array = gl.getParameter(gl.VIEWPORT);
		try
		{
			drawTexture();
		}
		catch (error:Dynamic)
		{
			__restoreBackTarget(framebuffer, viewport);
			throw error;
		}
		__restoreBackTarget(framebuffer, viewport);
	}

	private function __restoreBackTarget(framebuffer:GLFramebuffer, viewport:Int32Array):Void
	{
		gl.bindFramebuffer(gl.FRAMEBUFFER, framebuffer);
		gl.viewport(viewport[0], viewport[1], viewport[2], viewport[3]);
		__applyDepthStencil(__depthStencil);
		__applyScissor(false);
	}

	private function __applyStencil(face:Int, state:StencilState):Void
	{
		if (state == null) gl.stencilOpSeparate(face, gl.KEEP, gl.KEEP, gl.KEEP);
		else gl.stencilOpSeparate(face, __getGLStencilAction(state.stencilFail), __getGLStencilAction(state.depthFail), __getGLStencilAction(state.pass));
	}

	private function __flushTextures():Void
	{
		if (__program == null) return;
		if (__program.__format == GLSL)
		{
			if (__textures.length == 0) return;
			var unit:Int = gl.getParameter(gl.ACTIVE_TEXTURE);
			for (slot in 0...Std.int(Math.min(__textures.length, 8)))
			{
				final texture = __textures[slot];
				gl.activeTexture(gl.TEXTURE0 + slot);
				if (texture == null || texture.__context != this)
				{
					gl.bindTexture(gl.TEXTURE_2D, null);
					gl.bindTexture(gl.TEXTURE_CUBE_MAP, null);
				}
				else
				{
					gl.bindTexture(texture.__glTarget, texture.__getTexture());
					texture.__applySampler(__samplerStates[slot] ?? __defaultSamplerState);
				}
			}
			gl.activeTexture(unit);
			return;
		}
		if (__program.__samplerUniforms.length == 0) return;
		var activeUnit:Int = gl.getParameter(gl.ACTIVE_TEXTURE);
		for (sampler in __program.__samplerUniforms)
		{
			var slot = sampler.slot;
			var texture = __textures[slot];
			if (texture != null && (texture.__context != this || texture.__glTarget != sampler.target)) texture = null;
			var state = __samplerStates[slot];
			if (state == null) state = __defaultSamplerState;
			gl.activeTexture(gl.TEXTURE0 + slot);
			gl.uniform1i(sampler.location, slot);
			gl.bindTexture(sampler.target, texture == null ? null : texture.__getTexture());
			if (texture != null) texture.__applySampler(state);
			if (#if js sampler.alphaEnabled != null #else sampler.alphaEnabled >= 0 #end)
			{
				var alpha = texture == null ? null : texture.__alphaTexture;
				var unit = slot + 4;
				gl.uniform1i(sampler.alphaEnabled, alpha == null ? 0 : 1);
				gl.uniform1i(sampler.alpha, unit);
				gl.activeTexture(gl.TEXTURE0 + unit);
				gl.bindTexture(sampler.target, alpha == null ? null : alpha.__glTexture);
				if (alpha != null) alpha.__applySampler(state);
			}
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

	@:noCompletion private function __getGLCompareMode(mode:Context3DCompareMode, stencil:Bool = false):Int
	{
		return switch (mode)
		{
			case ALWAYS: gl.ALWAYS;
			case EQUAL: gl.EQUAL;
			case GREATER: gl.GREATER;
			case GREATER_EQUAL: gl.GEQUAL;
			case LESS: gl.LESS;
			case LESS_EQUAL: gl.LEQUAL;
			case NEVER: gl.NEVER;
			case NOT_EQUAL: gl.NOTEQUAL;
			default: if (stencil) gl.EQUAL else throw new IllegalOperationError();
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
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (gl != null && __gpuMemoryInfo != null)
		{
			__activeGL();
			var current:Int = gl.getParameter(__gpuMemoryInfo.GPU_MEMORY_INFO_CURRENT_AVAILABLE_VIDMEM_NVX);
			var total:Int = gl.getParameter(__gpuMemoryInfo.GPU_MEMORY_INFO_DEDICATED_VIDMEM_NVX);
			if (total > 0) return (total - current) * 1024;
		}
		#end
		return 0;
	}
}

#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
private typedef StencilState = {stencilFail:Context3DStencilAction, depthFail:Context3DStencilAction, pass:Context3DStencilAction};
#end
#else
typedef Context3D = flash.display3D.Context3D;
#end
