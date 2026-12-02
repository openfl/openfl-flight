package openfl.display3D.textures;

#if !flash
#if (js && flight_esm)
import flight.esm.Texture as FlightTexture;
#else
import flight.Texture as FlightTexture;
#end
import openfl.display.BitmapData;
import openfl.display3D.Context3D;
import openfl.display3D.Context3DTextureFormat;
import openfl.utils.ByteArray;
import openfl.utils._internal.ArrayBufferView;
#if (lime || (js && html5))
import openfl.display3D._internal.Stage3DGL;
import openfl.display3D._internal.Stage3DGL.UInt8Array;
#end

/** A two-dimensional texture resource. **/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.display.BitmapData)
@:access(openfl.display3D.Context3D)
@:final class Texture extends TextureBase
{
	@:noCompletion private function new(context:Context3D, width:Int, height:Int, format:Context3DTextureFormat, optimizeForRenderToTexture:Bool,
			streamingLevels:Int)
	{
		super(context);
		__width = width;
		__height = height;
		__optimizeForRenderToTexture = optimizeForRenderToTexture;
		__streamingLevels = streamingLevels;
		#if (lime || (js && html5))
		if (__initGLTexture(false)) return;
		#end
		__flightTexture = FlightTexture.createTexture2D({
			sampler: FlightTexture.createSampler({mipmaps: streamingLevels > 0})
		});
	}

	public function uploadCompressedTextureFromByteArray(data:ByteArray, byteArrayOffset:UInt, async:Bool = false):Void
	{
		#if (lime || (js && html5))
		__uploadATF(data, byteArrayOffset, async);
		#end
	}

	public function uploadFromBitmapData(source:BitmapData, miplevel:UInt = 0, generateMipmap:Bool = false):Void
	{
		if (source == null || miplevel >= 32) return;
		var width = __width >> miplevel;
		var height = __height >> miplevel;
		if (width == 0 && height == 0) return;
		if (width == 0) width = 1;
		if (height == 0) height = 1;
		if (source.width != width || source.height != height)
		{
			var resized = new BitmapData(width, height, true, 0);
			resized.draw(source);
			source = resized;
		}
		#if (lime || (js && html5))
		if (__glTexture != null)
		{
			__uploadGLBitmap(source, width, height, miplevel);
			return;
		}
		#end
		if (miplevel == 0 && __flightTexture != null) FlightTexture.setTextureSource(__flightTexture, source.__flightBitmap);
	}

	public function uploadFromByteArray(data:ByteArray, byteArrayOffset:UInt, miplevel:UInt = 0):Void
	{
		#if (lime || (js && html5))
		if (data != null && __glTexture != null) uploadFromTypedArray(new UInt8Array(Stage3DGL.byteBuffer(data), byteArrayOffset), miplevel);
		#end
	}

	public function uploadFromTypedArray(data:ArrayBufferView, miplevel:UInt = 0):Void
	{
		#if (lime || (js && html5))
		if (data == null || __glTexture == null || miplevel >= 32) return;
		var width = __width >> miplevel;
		var height = __height >> miplevel;
		if (width == 0 && height == 0) return;
		__uploadGLPixels(data, width == 0 ? 1 : width, height == 0 ? 1 : height, miplevel);
		#end
	}
}
#else
typedef Texture = flash.display3D.textures.Texture;
#end
