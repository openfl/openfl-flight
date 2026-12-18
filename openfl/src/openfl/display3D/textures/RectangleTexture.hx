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
		#if (openfl_flight_desktop_stage3d_wgpu_buffers && openfl_flight_stage3d_wgpu_preview)
		if (__initWgpuTexture(false, false)) return;
		#end
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (__initGLTexture(false, false)) return;
		#end
		#if !openfl_flight_native_host
		__flightTexture = FlightTexture.createTexture2D();
		#end
	}

	public function uploadFromBitmapData(source:BitmapData):Void
	{
		if (source == null) return;
		#if (openfl_flight_desktop_stage3d_wgpu_buffers && openfl_flight_stage3d_wgpu_preview)
		if (__wgpuTexture != null)
		{
			__uploadWgpuBitmap(source, __width, __height);
			return;
		}
		#end
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (__glTexture != null)
		{
			__uploadGLBitmap(source, __width, __height, 0);
			return;
		}
		#end
		#if !openfl_flight_native_host
		if (__flightTexture != null) FlightTexture.setTextureSource(__flightTexture, source.__flightBitmap);
		#end
	}

	public function uploadFromByteArray(data:ByteArray, byteArrayOffset:UInt):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (__glTexture != null #if (openfl_flight_desktop_stage3d_wgpu_texture_levels && openfl_flight_stage3d_wgpu_preview) || __wgpuTexture != null #end)
			uploadFromTypedArray(Stage3DGL.textureBytes(data, byteArrayOffset));
		#end
	}

	public function uploadFromTypedArray(data:ArrayBufferView):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		#if (openfl_flight_desktop_stage3d_wgpu_texture_levels && openfl_flight_stage3d_wgpu_preview)
		if (__wgpuTexture != null)
		{
			__wgpuTexture.uploadRaw(data);
			return;
		}
		#end
		if (__glTexture != null && data != null) __uploadGLPixels(data, __width, __height, 0);
		#end
	}
}
#else
typedef RectangleTexture = flash.display3D.textures.RectangleTexture;
#end
