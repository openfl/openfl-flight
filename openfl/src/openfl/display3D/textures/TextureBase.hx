package openfl.display3D.textures;

#if !flash
#if (js && flight_esm)
import flight.esm.types.texture_contract.Types.TextureLike as FlightTexture;
#elseif !openfl_flight_native_host
import flight.types.TextureLike as FlightTexture;
#end
import openfl.display3D.Context3D;
import openfl.events.EventDispatcher;
#if (openfl_flight_desktop_stage3d_wgpu_buffers && openfl_flight_stage3d_wgpu_preview)
import openfl.display3D._internal.Stage3DWgpuTexture;
#end
#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
import haxe.Timer;
import openfl.display3D._internal.Stage3DGL;
import openfl.display3D._internal.Stage3DGL.GLFramebuffer;
import openfl.display3D._internal.Stage3DGL.GLRenderbuffer;
import openfl.display3D._internal.Stage3DGL.GLTexture;
import openfl.display3D._internal.Stage3DGL.UInt8Array;
#if openfl_flight_native_host
import openfl.display3D._internal.Stage3DGL.NativeArrayBufferView;
#end
import openfl.display.BitmapData;
import openfl.display._internal.SamplerState;
import openfl.display3D._internal.ATFGPUFormat;
import openfl.display3D._internal.ATFReader;
import openfl.errors.Error;
import openfl.events.Event;
import openfl.utils.ByteArray;
import openfl.utils._internal.ArrayBufferView;
#end

/** Base class for textures created by a Context3D. **/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.display3D.Context3D)
class TextureBase extends EventDispatcher
{
	@:noCompletion private var __context:Context3D;
	#if (openfl_flight_desktop_stage3d_wgpu_buffers && openfl_flight_stage3d_wgpu_preview)
	private var __wgpuTexture:Stage3DWgpuTexture;

	private function __initWgpuTexture(cube:Bool = false, mipmaps:Bool = true):Bool
	{
		if (__context.__wgpu == null) return false;
		__wgpuTexture = new Stage3DWgpuTexture(__context.__wgpu.frame, __width, __height, cube, mipmaps, __context.__wgpu.flushCommands);
		__context.__ownResource(this, dispose);
		return true;
	}

	private function __uploadWgpuBitmap(source:BitmapData, width:Int, height:Int, side:Int = 0, level:Int = 0):Void
	{
		if (@:privateAccess source.__flightBitmap != null)
			__wgpuTexture.uploadBitmap(Stage3DGL.bitmapPixels(source, width, height, false), side, level);
	}
	#end
	#if !openfl_flight_native_host
	@:noCompletion private var __flightTexture:FlightTexture;
	#end
	@:noCompletion private var __height:Int;
	@:noCompletion private var __optimizeForRenderToTexture:Bool;
	@:noCompletion private var __streamingLevels:Int;
	@:noCompletion private var __width:Int;
	#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
	private var __glTexture:GLTexture;
	private var __alphaTexture:TextureBase;
	private var __framebuffer:GLFramebuffer;
	private var __depthStencil:GLRenderbuffer;
	private var __framebufferSide:Int = -1;
	private var __glTarget:Int;
	private var __glFormat:Int;
	private var __glInternalFormat:Int;
	private var __samplerState:SamplerState;
	private var __baseFaces:Int;
	private var __supportsMipmaps:Bool;
	private var __useUploadedMipmaps:Bool;
	private var __generatedMipmaps:Bool;
	private var __compressed:Bool;
	#end

	@:noCompletion private function new(context:Context3D)
	{
		super();
		__context = context;
	}

	public function dispose():Void
	{
		#if (openfl_flight_desktop_stage3d_wgpu_buffers && openfl_flight_stage3d_wgpu_preview)
		__wgpuTexture?.close();
		__wgpuTexture = null;
		#end
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		__context?.__forgetResource(this);
		if (__alphaTexture != null)
		{
			__alphaTexture.dispose();
			__alphaTexture = null;
		}
		if (__glTexture != null)
		{
			var gl = __context.__activeGL();
			if (gl != null)
			{
				if (__framebuffer != null) gl.deleteFramebuffer(__framebuffer);
				if (__depthStencil != null) gl.deleteRenderbuffer(__depthStencil);
				gl.deleteTexture(__glTexture);
			}
			__framebuffer = null;
			__depthStencil = null;
			__glTexture = null;
		}
		#end
		#if !openfl_flight_native_host
		__flightTexture = null;
		#end
		__context = null;
	}

	#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
	@:noCompletion private function __getTexture():GLTexture
	{
		return __glTexture;
	}

	private function __initGLTexture(cube:Bool, supportsMipmaps:Bool = true):Bool
	{
		var gl = __context.__activeGL();
		if (gl == null) return false;
		__glTexture = gl.createTexture();
		if (__glTexture == null) throw new Error("Unable to create texture");
		__glTarget = cube ? gl.TEXTURE_CUBE_MAP : gl.TEXTURE_2D;
		__supportsMipmaps = supportsMipmaps;
		__glFormat = __glInternalFormat = gl.RGBA;
		#if !js
		var bgra:Dynamic = gl.getExtension("EXT_bgra");
		if (bgra == null) bgra = gl.getExtension("EXT_texture_format_BGRA8888");
		if (bgra == null) bgra = gl.getExtension("APPLE_texture_format_BGRA8888");
		if (bgra != null)
		{
			__glFormat = bgra.BGRA_EXT;
			if (__context.__limitedGLProfile) __glInternalFormat = __glFormat;
		}
		#end
		try
		{
			if (!cube)
			{
				__uploadGLPixels(null, __width, __height, 0);
				if (__optimizeForRenderToTexture) __prepareGLFramebuffer();
			}
		}
		catch (error:Dynamic)
		{
			dispose();
			throw error;
		}
		__context.__ownResource(this, dispose);
		return true;
	}

	private function __uploadGLBitmap(source:BitmapData, width:Int, height:Int, level:Int, ?side:Int):Void
	{
		final gl = __context?.gl;
		if (gl == null) return;
		if (@:privateAccess source.__flightBitmap == null) return;
		final pixels = Stage3DGL.bitmapPixels(source, width, height, __glFormat != gl.RGBA);
		__uploadGLPixels(pixels, width, height, level, side);
	}

	private function __uploadGLPixels(data:ArrayBufferView, width:Int, height:Int, level:Int, ?side:Int):Void
	{
		var gl = __context.__activeGL();
		if (gl == null) return;
		var binding = __glTarget == gl.TEXTURE_2D ? gl.TEXTURE_BINDING_2D : gl.TEXTURE_BINDING_CUBE_MAP;
		var previous:GLTexture = gl.getParameter(binding);
		var target = side == null ? __glTarget : gl.TEXTURE_CUBE_MAP_POSITIVE_X + side;
		#if openfl_flight_native_host
		final view:NativeArrayBufferView = cast data;
		#else
		final view = data;
		#end
		if (width < 0 || height < 0 || (view != null && view.byteLength < width * height * 4.0))
			throw new openfl.errors.RangeError("Bad Input Size");
		gl.bindTexture(__glTarget, __glTexture);
		try
		{
			#if openfl_flight_native_host
			gl.texImage2DRange(target, level, __glInternalFormat, width, height, 0, __glFormat, gl.UNSIGNED_BYTE, view?.buffer,
				view == null ? 0 : view.byteOffset, view?.byteLength);
			#else
			gl.texImage2D(target, level, __glInternalFormat, width, height, 0, __glFormat, gl.UNSIGNED_BYTE, view);
			#end
		}
		catch (error:Dynamic)
		{
			gl.bindTexture(__glTarget, previous);
			throw error;
		}
		gl.bindTexture(__glTarget, previous);
		if (level == 0)
		{
			if (side != null) __baseFaces |= 1 << side;
			__generatedMipmaps = false;
			if (__compressed)
			{
				__compressed = false;
				__useUploadedMipmaps = false;
				if (__alphaTexture != null) __alphaTexture.dispose();
				__alphaTexture = null;
			}
		}
		else __useUploadedMipmaps = true;
	}

	private function __uploadATF(data:ByteArray, byteArrayOffset:UInt, async:Bool):Void
	{
		#if (openfl_flight_desktop_stage3d_wgpu_texture_levels && openfl_flight_stage3d_wgpu_preview)
		if (__wgpuTexture != null)
		{
			if (!async) __wgpuTexture.uploadATF(data, byteArrayOffset);
			else Timer.delay(function():Void {
				if (__wgpuTexture == null) return;
				__wgpuTexture.uploadATF(data, byteArrayOffset);
				dispatchEvent(new Event(Event.TEXTURE_READY));
			}, 1);
			return;
		}
		#end
		if (__glTexture == null) return;
		if (!async) __loadATF(data, byteArrayOffset);
		else Timer.delay(function():Void {
			if (__glTexture == null || __context.gl == null) return;
			__loadATF(data, byteArrayOffset);
			dispatchEvent(new Event(Event.TEXTURE_READY));
		}, 1);
	}

	private function __loadATF(data:ByteArray, byteArrayOffset:UInt):Void
	{
		var gl = __context.__activeGL();
		if (gl == null) return;
		var cube = __glTarget == gl.TEXTURE_CUBE_MAP;
		var reader = new ATFReader(data, byteArrayOffset);
		var alpha = reader.readHeader(__width, __height, cube);
		var formats = __compressedATFFormats(alpha);
		var candidates:Array<Array<CompressedATFBlock>> = [];
		reader.readTextures(function(side, level, gpuFormat, width, height, bytes):Void {
			var format = formats[gpuFormat];
			if (format == null) return;
			var blocks = candidates[gpuFormat];
			if (blocks == null) candidates[gpuFormat] = blocks = [];
			blocks.push({side: side, level: level, format: format, width: width, height: height, bytes: bytes});
		});
		var gpuFormat = 0;
		while (gpuFormat < candidates.length && candidates[gpuFormat] == null) gpuFormat++;
		var blocks = candidates[gpuFormat];
		var splitAlpha = alpha && gpuFormat == ATFGPUFormat.ETC1 && blocks != null;

		var newAlpha:TextureBase = null;
		if (splitAlpha)
		{
			newAlpha = new TextureBase(__context);
			newAlpha.__width = __width;
			newAlpha.__height = __height;
			newAlpha.__initGLTexture(cube);
			newAlpha.__useUploadedMipmaps = true;
		}
		var binding = cube ? gl.TEXTURE_BINDING_CUBE_MAP : gl.TEXTURE_BINDING_2D;
		var previous:GLTexture = gl.getParameter(binding);
		try
		{
			if (blocks != null) for (block in blocks)
			{
				var target = cube ? gl.TEXTURE_CUBE_MAP_POSITIVE_X + block.side : gl.TEXTURE_2D;
				var buffer = Stage3DGL.byteBuffer(block.bytes);
				var length = Std.int(splitAlpha ? block.bytes.length / 2 : block.bytes.length);
				gl.bindTexture(__glTarget, __glTexture);
				gl.compressedTexImage2D(target, block.level, block.format, block.width, block.height, 0, #if openfl_flight_native_host buffer.sub(0, length) #else new UInt8Array(buffer, 0, length) #end);
				if (splitAlpha)
				{
					gl.bindTexture(__glTarget, newAlpha.__glTexture);
					gl.compressedTexImage2D(target, block.level, block.format, block.width, block.height, 0, #if openfl_flight_native_host buffer.sub(length, length) #else new UInt8Array(buffer, length, length) #end);
				}
				if (cube && block.level == 0) __baseFaces |= 1 << block.side;
			}
		}
		catch (error:Dynamic)
		{
			gl.bindTexture(__glTarget, previous);
			if (newAlpha != null) newAlpha.dispose();
			throw error;
		}
		gl.bindTexture(__glTarget, previous);
		if (__alphaTexture != null) __alphaTexture.dispose();
		__alphaTexture = newAlpha;
		__useUploadedMipmaps = __compressed = blocks != null;
		if (blocks == null)
		{
			if (cube) for (side in 0...6) __uploadGLPixels(null, __width, __height, 0, side);
			else __uploadGLPixels(null, __width, __height, 0);
		}
	}

	private function __compressedATFFormats(alpha:Bool):Array<Null<Int>>
	{
		var gl = __context.gl;
		var formats:Array<Null<Int>> = [];
		var dxt:Dynamic = gl.getExtension(#if js "WEBGL_compressed_texture_s3tc" #else "EXT_texture_compression_s3tc" #end);
		var etc:Dynamic = gl.getExtension(#if js "WEBGL_compressed_texture_etc1" #else "OES_compressed_ETC1_RGB8_texture" #end);
		var pvrtc:Dynamic = gl.getExtension(#if js "WEBGL_compressed_texture_pvrtc" #else "IMG_texture_compression_pvrtc" #end);
		#if js
		if (pvrtc == null) pvrtc = gl.getExtension("WEBKIT_WEBGL_compressed_texture_pvrtc");
		#end
		if (dxt != null) formats[ATFGPUFormat.DXT] = alpha ? dxt.COMPRESSED_RGBA_S3TC_DXT5_EXT : dxt.COMPRESSED_RGBA_S3TC_DXT1_EXT;
		if (etc != null) formats[ATFGPUFormat.ETC1] = #if js etc.COMPRESSED_RGB_ETC1_WEBGL #else etc.ETC1_RGB8_OES #end;
		if (pvrtc != null) formats[ATFGPUFormat.PVRTC] = alpha ? pvrtc.COMPRESSED_RGBA_PVRTC_4BPPV1_IMG : pvrtc.COMPRESSED_RGB_PVRTC_4BPPV1_IMG;
		return formats;
	}

	private function __applySampler(state:SamplerState):Void
	{
		var gl = __context.gl;
		if (__supportsMipmaps && (__glTarget == gl.TEXTURE_2D || __baseFaces == 0x3F) && state.mipfilter != MIPNONE && !__generatedMipmaps
			&& !__useUploadedMipmaps)
		{
			gl.generateMipmap(__glTarget);
			__generatedMipmaps = true;
		}
		if (state.equals(__samplerState)) return;
		var wrapS = switch (state.wrap)
		{
			case CLAMP, CLAMP_U_REPEAT_V: gl.CLAMP_TO_EDGE;
			case REPEAT, REPEAT_U_CLAMP_V: gl.REPEAT;
			default: throw new Error("wrap bad enum");
		};
		var wrapT = state.wrap == REPEAT || state.wrap == CLAMP_U_REPEAT_V ? gl.REPEAT : gl.CLAMP_TO_EDGE;
		var nearest = state.filter == NEAREST;
		var mag = nearest ? gl.NEAREST : gl.LINEAR;
		var min = switch (state.mipfilter)
		{
			case MIPNONE: mag;
			case MIPNEAREST: nearest ? gl.NEAREST_MIPMAP_NEAREST : gl.LINEAR_MIPMAP_NEAREST;
			case MIPLINEAR: nearest ? gl.NEAREST_MIPMAP_LINEAR : gl.LINEAR_MIPMAP_LINEAR;
			default: throw new Error("mipfilter bad enum");
		};
		gl.texParameteri(__glTarget, gl.TEXTURE_MIN_FILTER, min);
		gl.texParameteri(__glTarget, gl.TEXTURE_MAG_FILTER, mag);
		gl.texParameteri(__glTarget, gl.TEXTURE_WRAP_S, wrapS);
		gl.texParameteri(__glTarget, gl.TEXTURE_WRAP_T, wrapT);
		final anisotropy = __context.__anisotropy;
		if (anisotropy != null)
		{
			final samples = switch (state.filter)
			{
				case ANISOTROPIC2X: 2;
				case ANISOTROPIC4X: 4;
				case ANISOTROPIC8X: 8;
				case ANISOTROPIC16X: 16;
				default: 1;
			};
			gl.texParameterf(__glTarget, anisotropy.parameter, Math.min(samples, anisotropy.maximum));
		}
		__samplerState = state.clone();
	}

	private function __prepareGLFramebuffer():Void
	{
		final gl = __context.gl;
		final target = __context.__stageGL2 == null ? gl.FRAMEBUFFER : Stage3DGL.DRAW_FRAMEBUFFER;
		final previous:GLFramebuffer = gl.getParameter(gl.FRAMEBUFFER_BINDING);
		try __bindFramebuffer(true, 0, target) catch (error:Dynamic)
		{
			gl.bindFramebuffer(target, previous);
			throw error;
		}
		gl.bindFramebuffer(target, previous);
	}

	private function __bindFramebuffer(depthStencil:Bool, side:Int, framebufferTarget:Int = 0):Void
	{
		var gl = __context.gl;
		final target = framebufferTarget == 0 ? gl.FRAMEBUFFER : framebufferTarget;
		var cube = __glTarget == gl.TEXTURE_CUBE_MAP;
		if (cube && __baseFaces != 0x3F)
		{
			// WebGL requires a complete cube map before a face can be rendered to.
			for (face in 0...6)
			{
				if ((__baseFaces & (1 << face)) == 0) __uploadGLPixels(null, __width, __height, 0, face);
			}
		}
		if (__framebuffer == null) __framebuffer = gl.createFramebuffer();
		if (__framebuffer == null) throw new Error("Unable to create texture framebuffer");
		gl.bindFramebuffer(target, __framebuffer);
		var changed = __framebufferSide != side;
		if (changed)
		{
			var textureTarget = cube ? gl.TEXTURE_CUBE_MAP_POSITIVE_X + side : gl.TEXTURE_2D;
			gl.framebufferTexture2D(target, gl.COLOR_ATTACHMENT0, textureTarget, __glTexture, 0);
		}
		if (depthStencil && __depthStencil == null)
		{
			var previous:GLRenderbuffer = gl.getParameter(gl.RENDERBUFFER_BINDING);
			__depthStencil = gl.createRenderbuffer();
			if (__depthStencil == null) throw new Error("Unable to create texture depth and stencil storage");
			try
			{
				gl.bindRenderbuffer(gl.RENDERBUFFER, __depthStencil);
				var version:String = gl.getParameter(gl.VERSION);
				var sized = !__context.__limitedGLProfile || StringTools.startsWith(version, "WebGL 2") || StringTools.startsWith(version, "OpenGL ES 3");
				gl.renderbufferStorage(gl.RENDERBUFFER, sized ? Stage3DGL.DEPTH24_STENCIL8 : gl.DEPTH_STENCIL, __width, __height);
				gl.framebufferRenderbuffer(target, gl.DEPTH_STENCIL_ATTACHMENT, gl.RENDERBUFFER, __depthStencil);
			}
			catch (error:Dynamic)
			{
				gl.bindRenderbuffer(gl.RENDERBUFFER, previous);
				throw error;
			}
			gl.bindRenderbuffer(gl.RENDERBUFFER, previous);
			changed = true;
		}
		if ((changed || __context.enableErrorChecking) && gl.checkFramebufferStatus(target) != gl.FRAMEBUFFER_COMPLETE)
			throw new Error("Incomplete Context3D texture framebuffer");
		__framebufferSide = side;
	}
	#end
}
#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
private typedef CompressedATFBlock =
{
	var side:Int;
	var level:Int;
	var format:Int;
	var width:Int;
	var height:Int;
	var bytes:ByteArray;
}
#end
#else
typedef TextureBase = flash.display3D.textures.TextureBase;
#end
