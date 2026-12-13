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
		#if (openfl_flight_desktop_stage3d_wgpu_buffers && openfl_flight_stage3d_wgpu_preview)
		if (__initWgpuTexture()) return;
		#end
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (__initGLTexture(false)) return;
		#end
		#if !openfl_flight_native_host
		__flightTexture = FlightTexture.createTexture2D({
			sampler: FlightTexture.createSampler({mipmaps: streamingLevels > 0})
		});
		#end
	}

	public function uploadCompressedTextureFromByteArray(data:ByteArray, byteArrayOffset:UInt, async:Bool = false):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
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
		#if (openfl_flight_desktop_stage3d_wgpu_buffers && openfl_flight_stage3d_wgpu_preview)
		if (__wgpuTexture != null)
		{
			#if openfl_flight_desktop_stage3d_wgpu_texture_levels
			__uploadWgpuBitmap(source, width, height, 0, miplevel);
			#else
			if (miplevel == 0) __uploadWgpuBitmap(source, width, height);
			#end
			return;
		}
		#end
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (__glTexture != null)
		{
			__uploadGLBitmap(source, width, height, miplevel);
			return;
		}
		#end
		#if !openfl_flight_native_host
		if (miplevel == 0 && __flightTexture != null) FlightTexture.setTextureSource(__flightTexture, source.__flightBitmap);
		#end
	}

	public function uploadFromByteArray(data:ByteArray, byteArrayOffset:UInt, miplevel:UInt = 0):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (__glTexture != null #if (openfl_flight_desktop_stage3d_wgpu_texture_levels && openfl_flight_stage3d_wgpu_preview) || __wgpuTexture != null #end)
			uploadFromTypedArray(Stage3DGL.textureBytes(data, byteArrayOffset), miplevel);
		#end
	}

	public function uploadFromTypedArray(data:ArrayBufferView, miplevel:UInt = 0):Void
	{
		#if ((!lime_flight && lime) || (js && html5) || openfl_flight_native_host)
		if (data == null || miplevel >= 32) return;
		var width = __width >> miplevel;
		var height = __height >> miplevel;
		if (width == 0 && height == 0) return;
		#if (openfl_flight_desktop_stage3d_wgpu_texture_levels && openfl_flight_stage3d_wgpu_preview)
		if (__wgpuTexture != null)
		{
			__wgpuTexture.uploadRaw(data, 0, miplevel);
			return;
		}
		#end
		if (__glTexture == null) return;
		__uploadGLPixels(data, width == 0 ? 1 : width, height == 0 ? 1 : height, miplevel);
		#end
	}
}
#else
typedef Texture = flash.display3D.textures.Texture;
#end
