package openfl.display3D._internal;

#if (openfl_flight_desktop_stage3d_wgpu_batch && openfl_flight_stage3d_wgpu_preview)
import flight.WgpuRenderState;
import haxe.io.Bytes;
import openfl.display._internal.FlightDesktopFrame;
#if openfl_flight_desktop_stage3d_wgpu_frame_batch
import openfl.display._internal.FlightDesktopFrame.FlightDesktopRenderPass;
import openfl.display._internal.FlightDesktopFrame.FlightDesktopRenderPassHandle;
#end
import openfl.errors.Error;

#if hl
private typedef BatchHandle = hl.Bytes;
private typedef StatsOutput = hl.Bytes;
#else
private typedef BatchHandle = cpp.Star<cpp.Void>;
private typedef StatsOutput = cpp.RawPointer<cpp.UInt8>;
#end

typedef Stage3DWgpuCommandStats = {hits:Int, misses:Int, submissions:Int, frameBatches:Int};

/** Orders native commands and owns the reusable readback buffer for one context. **/
@:noCompletion
@:access(openfl.display._internal.FlightDesktopFrame)
@:access(openfl.display._internal.FlightDesktopFrame.FlightDesktopRenderPass)
@:allow(openfl.display3D._internal.Stage3DWgpuDraw)
@:allow(openfl.display3D._internal.Stage3DWgpuLayer)
class Stage3DWgpuBatch
{
	private var handle:BatchHandle;

	public function new(frame:FlightDesktopFrame)
	{
		handle = Stage3DWgpuBatchAbi.create(frame.state);
		if (handle == null) throw new Error("Unable to allocate a Winit Stage3D command batch.");
	}

	public function flush():Void
	{
		if (handle != null) Stage3DWgpuBatchAbi.flush(handle);
	}

	#if openfl_flight_desktop_stage3d_wgpu_frame_batch
	public function prepend(pass:FlightDesktopRenderPass):Bool
	{
		return Stage3DWgpuBatchAbi.prepend(pass.handle, handle);
	}
	#end

	public function stats():Stage3DWgpuCommandStats
	{
		final result = Bytes.alloc(12);
		final data = result.getData();
		final output = #if hl data.bytes #else cpp.Pointer.arrayElem(data, 0).raw #end;
		Stage3DWgpuBatchAbi.stats(handle, output);
		return {hits: result.getInt32(0), misses: result.getInt32(4), submissions: result.getInt32(8),
			frameBatches: #if openfl_flight_desktop_stage3d_wgpu_frame_batch Stage3DWgpuBatchAbi.frameCount(handle) #else 0 #end};
	}

	public function close():Void
	{
		if (handle == null) return;
		Stage3DWgpuBatchAbi.destroy(handle);
		handle = null;
	}
}

#if cpp
@:include("openfl_desktop_stage3d_wgpu.h")
#end
private extern class Stage3DWgpuBatchAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_batch_create") #else @:native("openfl_desktop_stage3d_wgpu_batch_create") #end
	static function create(state:WgpuRenderState):BatchHandle;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_batch_flush") #else @:native("openfl_desktop_stage3d_wgpu_batch_flush") #end
	static function flush(batch:BatchHandle):Void;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_batch_destroy") #else @:native("openfl_desktop_stage3d_wgpu_batch_destroy") #end
	static function destroy(batch:BatchHandle):Void;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_batch_stats") #else @:native("openfl_desktop_stage3d_wgpu_batch_stats") #end
	static function stats(batch:BatchHandle, output:StatsOutput):Void;

	#if openfl_flight_desktop_stage3d_wgpu_frame_batch
	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_batch_frame_count") #else @:native("openfl_desktop_stage3d_wgpu_batch_frame_count") #end
	static function frameCount(batch:BatchHandle):Int;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_batch_prepend") #else @:native("openfl_desktop_stage3d_wgpu_batch_prepend") #end
	static function prepend(pass:FlightDesktopRenderPassHandle, batch:BatchHandle):Bool;
	#end
}
#end
