package openfl.display3D.textures;

#if !flash
#if (js && flight_esm)
import flight.esm.Texture as FlightTexture;
#elseif !openfl_flight_native_host
import flight.Texture as FlightTexture;
#end
import openfl.display.BitmapData;
import openfl.display3D.Context3D;
import openfl.display3D.Context3DTextureFormat;
import openfl.utils.ByteArray;
import openfl.utils._internal.ArrayBufferView;
#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
import openfl.display3D._internal.Stage3DGL;
import openfl.display3D._internal.Stage3DGL.UInt8Array;
#end

/** A six-sided cube-map texture resource. **/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.display.BitmapData)
@:access(openfl.display3D.Context3D)
@:final class CubeTexture extends TextureBase
{
	@:noCompletion private var __size:Int;

	@:noCompletion private function new(context:Context3D, size:Int, format:Context3DTextureFormat, optimizeForRenderToTexture:Bool, streamingLevels:Int)
	{
		super(context);
		__size = size;
		__width = size;
		__height = size;
		__optimizeForRenderToTexture = optimizeForRenderToTexture;
		__streamingLevels = streamingLevels;
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (__initGLTexture(true)) return;
		#end
		// createCubeTexture() copies its default face array through JavaScript-style
		// Array.slice dispatch, which is unavailable on Flight's pure-eval runtime.
		// The generic public factory produces the same cube entity without that copy.
		#if !openfl_flight_native_host
		__flightTexture = cast FlightTexture.createTexture(cast {
			dimension: "cube",
			sampler: FlightTexture.createSampler({mipmaps: streamingLevels > 0}),
			sources: null
		});
		#end
	}

	public function uploadCompressedTextureFromByteArray(data:ByteArray, byteArrayOffset:UInt, async:Bool = false):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		__uploadATF(data, byteArrayOffset, async);
		#end
	}

	public function uploadFromBitmapData(source:BitmapData, side:UInt, miplevel:UInt = 0, generateMipmap:Bool = false):Void
	{
		if (source == null || miplevel >= 32) return;
		var size = __size >> miplevel;
		if (size == 0) return;
		if (side > 5) throw new openfl.errors.IllegalOperationError();
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (__glTexture != null)
		{
			__uploadGLBitmap(source, size, size, miplevel, side);
			return;
		}
		#end
		#if !openfl_flight_native_host
		if (miplevel == 0 && __flightTexture != null) FlightTexture.setCubeTextureFace(cast __flightTexture, side, source.__flightBitmap);
		#end
	}

	public function uploadFromByteArray(data:ByteArray, byteArrayOffset:UInt, side:UInt, miplevel:UInt = 0):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (data != null && __glTexture != null) uploadFromTypedArray(#if openfl_flight_native_host UInt8Array.fromBytes(Stage3DGL.byteBuffer(data), byteArrayOffset) #else new UInt8Array(Stage3DGL.byteBuffer(data), byteArrayOffset) #end, side, miplevel);
		#end
	}

	public function uploadFromTypedArray(data:ArrayBufferView, side:UInt, miplevel:UInt = 0):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (data == null || __glTexture == null || miplevel >= 32) return;
		var size = __size >> miplevel;
		if (size == 0) return;
		if (side > 5) throw new openfl.errors.IllegalOperationError();
		__uploadGLPixels(data, size, size, miplevel, side);
		#end
	}
}
#else
typedef CubeTexture = flash.display3D.textures.CubeTexture;
#end
