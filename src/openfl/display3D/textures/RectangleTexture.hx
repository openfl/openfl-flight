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

/** A non-power-of-two rectangular texture resource. **/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.display.BitmapData)
@:access(openfl.display3D.Context3D)
@:final class RectangleTexture extends TextureBase
{
	@:noCompletion private function new(context:Context3D, width:Int, height:Int, format:Context3DTextureFormat, optimizeForRenderToTexture:Bool)
	{
		super(context);
		__width = width;
		__height = height;
		__optimizeForRenderToTexture = optimizeForRenderToTexture;
		#if (lime || (js && html5))
		if (__initGLTexture(false, false)) return;
		#end
		__flightTexture = FlightTexture.createTexture2D();
	}

	public function uploadFromBitmapData(source:BitmapData):Void
	{
		if (source == null) return;
		#if (lime || (js && html5))
		if (__glTexture != null)
		{
			__uploadGLBitmap(source, __width, __height, 0);
			return;
		}
		#end
		if (__flightTexture != null) FlightTexture.setTextureSource(__flightTexture, source.__flightBitmap);
	}

	public function uploadFromByteArray(data:ByteArray, byteArrayOffset:UInt):Void
	{
		#if (lime || (js && html5))
		if (data != null && __glTexture != null) uploadFromTypedArray(new UInt8Array(Stage3DGL.byteBuffer(data), byteArrayOffset));
		#end
	}

	public function uploadFromTypedArray(data:ArrayBufferView):Void
	{
		#if (lime || (js && html5))
		if (__glTexture != null && data != null) __uploadGLPixels(data, __width, __height, 0);
		#end
	}
}
#else
typedef RectangleTexture = flash.display3D.textures.RectangleTexture;
#end
