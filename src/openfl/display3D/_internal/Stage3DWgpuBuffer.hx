package openfl.display3D._internal;

#if (openfl_flight_desktop_stage3d_wgpu_buffers && openfl_flight_stage3d_wgpu_preview)
import flight.WgpuRenderState;
import haxe.io.Bytes;
import openfl.display._internal.FlightDesktopFrame;
import openfl.display3D._internal.Stage3DGL.NativeArrayBufferView;
import openfl.errors.Error;
import openfl.utils._internal.ArrayBufferView;

#if (openfl_flight_stage3d_wgpu_stock && (hl || cpp))
private typedef BufferHandle = openfl.display3D._internal.Stage3DWgpuStock.StockBuffer;
#else
#if hl
private typedef BufferHandle = hl.Bytes;
#else
private typedef BufferHandle = cpp.Star<cpp.Void>;
#end
#end

@:noCompletion
@:access(openfl.display._internal.FlightDesktopFrame)
class Stage3DWgpuBuffer
{
	@:allow(openfl.display3D._internal.Stage3DWgpuDraw) private var handle:BufferHandle;
	private final beforeUpload:Void->Void;

	public function new(frame:FlightDesktopFrame, capacity:Float, index:Bool, beforeUpload:Void->Void)
	{
		this.beforeUpload = beforeUpload;
		if (capacity <= 0 || capacity > 0x7FFFFFFF) throw new Error("Bad Input Size");
		handle = Stage3DWgpuBufferAbi.create(frame.state, Std.int(capacity), index);
		if (handle == null) throw new Error("Unable to allocate a Winit Stage3D buffer.");
	}

	public function upload(data:ArrayBufferView):Void
	{
		if (handle == null || data == null) return;
		final view:NativeArrayBufferView = data;
		final storage:Bytes = view.buffer;
		final length = view.byteLength;
		final offset = view.byteOffset;
		final bytes = storage.getData();
		beforeUpload();
		#if hl
		final source = length == 0 ? null : bytes.bytes.offset(offset);
		#else
		final source = length == 0 ? null : cpp.Pointer.arrayElem(bytes, offset).constRaw;
		#end
		if (!Stage3DWgpuBufferAbi.upload(handle, source, length)) throw new Error("Bad Input Size");
	}

	public function close():Void
	{
		if (handle == null) return;
		Stage3DWgpuBufferAbi.destroy(handle);
		handle = null;
	}
}

#if (openfl_flight_stage3d_wgpu_stock && (hl || cpp))
private typedef Stage3DWgpuBufferAbi = openfl.display3D._internal.Stage3DWgpuStock.StockBufferAbi;
#else
#if cpp
@:include("openfl_desktop_stage3d_wgpu.h")
#end
private extern class Stage3DWgpuBufferAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_buffer_create") #else @:native("openfl_desktop_stage3d_wgpu_buffer_create") #end
	static function create(state:WgpuRenderState, capacity:Int, index:Bool):BufferHandle;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_buffer_upload") #else @:native("openfl_desktop_stage3d_wgpu_buffer_upload") #end
	static function upload(buffer:BufferHandle, bytes:#if hl hl.Bytes #else cpp.RawConstPointer<cpp.UInt8> #end, length:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_buffer_destroy") #else @:native("openfl_desktop_stage3d_wgpu_buffer_destroy") #end
	static function destroy(buffer:BufferHandle):Void;
}
#end
#end
