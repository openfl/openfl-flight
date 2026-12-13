package openfl.display3D._internal;

#if (openfl_flight_desktop_stage3d_wgpu_buffers && openfl_flight_stage3d_wgpu_preview)
import flight.WgpuRenderState;
import haxe.io.Bytes;
import openfl.display._internal.FlightDesktopFrame;
import openfl.display3D._internal.Stage3DGL.NativeArrayBufferView;
import openfl.display3D._internal.Stage3DGL.UInt8Array;
import openfl.errors.Error;

#if hl
private typedef TextureHandle = hl.Bytes;
#else
private typedef TextureHandle = cpp.Star<cpp.Void>;
#end

@:noCompletion
@:access(openfl.display._internal.FlightDesktopFrame)
class Stage3DWgpuTexture
{
	@:allow(openfl.display3D._internal.Stage3DWgpuDraw) private var handle:TextureHandle;

	public function new(frame:FlightDesktopFrame, width:Int, height:Int)
	{
		handle = Stage3DWgpuTextureAbi.create(frame.state, width, height);
		if (handle == null) throw new Error("Unable to allocate a Winit Stage3D texture.");
	}

	public function upload(pixels:UInt8Array):Void
	{
		if (handle == null || pixels.length == 0) return;
		final view:NativeArrayBufferView = #if (!lime_flight && lime) pixels #else pixels.view #end;
		final storage:Bytes = view.buffer;
		final data = storage.getData();
		#if hl
		final source = data.bytes.offset(view.byteOffset);
		#else
		final source = cpp.Pointer.arrayElem(data, view.byteOffset).constRaw;
		#end
		if (!Stage3DWgpuTextureAbi.upload(handle, source, view.byteLength)) throw new Error("Invalid Winit Stage3D texture pixels.");
	}

	public function close():Void
	{
		if (handle == null) return;
		Stage3DWgpuTextureAbi.destroy(handle);
		handle = null;
	}
}

#if cpp
@:include("openfl_desktop_stage3d_wgpu.h")
#end
private extern class Stage3DWgpuTextureAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_texture_create") #else @:native("openfl_desktop_stage3d_wgpu_texture_create") #end
	static function create(state:WgpuRenderState, width:Int, height:Int):TextureHandle;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_texture_upload") #else @:native("openfl_desktop_stage3d_wgpu_texture_upload") #end
	static function upload(texture:TextureHandle, bytes:#if hl hl.Bytes #else cpp.RawConstPointer<cpp.UInt8> #end, length:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_texture_destroy") #else @:native("openfl_desktop_stage3d_wgpu_texture_destroy") #end
	static function destroy(texture:TextureHandle):Void;
}
#end
