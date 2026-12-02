package openfl.display3D.textures;

#if !flash
import flight.types.TextureLike as FlightTexture;
import openfl.display3D.Context3D;
import openfl.events.EventDispatcher;
#if lime
import flight.Bitmap as FlightBitmap;
import flight._internal._UInt8ClampedArray as FlightUInt8ClampedArray;
import lime.graphics.opengl.GLTexture;
import lime.utils.UInt8Array;
import openfl.display.BitmapData;
import openfl.display._internal.SamplerState;
import openfl.errors.Error;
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
	@:noCompletion private var __flightTexture:FlightTexture;
	@:noCompletion private var __height:Int;
	@:noCompletion private var __optimizeForRenderToTexture:Bool;
	@:noCompletion private var __streamingLevels:Int;
	@:noCompletion private var __width:Int;
	#if lime
	private var __glTexture:GLTexture;
	private var __glTarget:Int;
	private var __glFormat:Int;
	private var __glInternalFormat:Int;
	private var __samplerState:SamplerState;
	private var __baseFaces:Int;
	private var __supportsMipmaps:Bool;
	private var __useUploadedMipmaps:Bool;
	private var __generatedMipmaps:Bool;
	#end

	@:noCompletion private function new(context:Context3D)
	{
		super();
		__context = context;
	}

	public function dispose():Void
	{
		#if lime
		if (__glTexture != null)
		{
			if (__context.gl != null) __context.__activeGL().deleteTexture(__glTexture);
			__glTexture = null;
		}
		#end
		__flightTexture = null;
		__context = null;
	}

	#if lime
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
		if (!cube) __uploadGLPixels(null, __width, __height, 0);
		return true;
	}

	private function __uploadGLBitmap(source:BitmapData, width:Int, height:Int, level:Int, ?side:Int):Void
	{
		var bitmap = @:privateAccess source.__flightBitmap;
		if (bitmap == null) return;
		var rgba = new FlightUInt8ClampedArray(width * height * 4);
		FlightBitmap.extractBitmapPixels(rgba, FlightBitmap.createBitmapRegion(bitmap, 0, 0, width, height));
		var pixels = new UInt8Array(rgba.length);
		var bgra = __glFormat != __context.gl.RGBA;
		for (offset in 0...rgba.length)
		{
			var component = offset & 3;
			pixels[offset] = rgba[bgra && (component == 0 || component == 2) ? offset ^ 2 : offset];
		}
		__uploadGLPixels(pixels, width, height, level, side);
	}

	private function __uploadGLPixels(data:ArrayBufferView, width:Int, height:Int, level:Int, ?side:Int):Void
	{
		var gl = __context.__activeGL();
		if (gl == null) return;
		var binding = __glTarget == gl.TEXTURE_2D ? gl.TEXTURE_BINDING_2D : gl.TEXTURE_BINDING_CUBE_MAP;
		var previous:GLTexture = gl.getParameter(binding);
		var target = side == null ? __glTarget : gl.TEXTURE_CUBE_MAP_POSITIVE_X + side;
		gl.bindTexture(__glTarget, __glTexture);
		gl.texImage2D(target, level, __glInternalFormat, width, height, 0, __glFormat, gl.UNSIGNED_BYTE, data);
		gl.bindTexture(__glTarget, previous);
		if (level == 0)
		{
			if (side != null) __baseFaces |= 1 << side;
			__generatedMipmaps = false;
		}
		else __useUploadedMipmaps = true;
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
		__samplerState = state.clone();
	}
	#end
}
#else
typedef TextureBase = flash.display3D.textures.TextureBase;
#end
