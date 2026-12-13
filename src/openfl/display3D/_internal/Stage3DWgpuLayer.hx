package openfl.display3D._internal;

#if openfl_flight_desktop_stage3d_wgpu_composition
import flight.WgpuRenderState;
import haxe.io.Bytes;
import openfl.display._internal.FlightDesktopFrame;
import openfl.display._internal.FlightDesktopFrame.FlightDesktopRenderPass;
import openfl.display._internal.FlightDesktopFrame.FlightDesktopRenderPassHandle;

#if hl
private typedef LayerHandle = hl.Bytes;
#else
private typedef LayerHandle = cpp.Star<cpp.Void>;
#end

/** Owns a color target and lends its texture to the desktop composition pass. **/
@:noCompletion
@:access(openfl.display._internal.FlightDesktopFrame)
class Stage3DWgpuLayer
{
	public final width:Int;
	public final height:Int;
	private final frame:FlightDesktopFrame;
	private var layer:LayerHandle;

	public function new(frame:FlightDesktopFrame, width:Int, height:Int)
	{
		this.frame = frame;
		this.width = width;
		this.height = height;
		layer = Stage3DWgpuLayerAbi.create(frame.state, width, height);
		if (layer == null) throw new openfl.errors.Error("Unable to allocate a Stage3D color target.");
	}

	public function clear(red:Float, green:Float, blue:Float, alpha:Float):Void
	{
		if (layer != null && !Stage3DWgpuLayerAbi.clear(frame.state, layer, red, green, blue, alpha))
			throw new openfl.errors.Error("Unable to clear the Stage3D color target.");
	}

	public function readPixels():Bytes
	{
		if (layer == null) return null;
		final pixels = Bytes.alloc(width * height * 4);
		final data = pixels.getData();
		#if hl
		final output = data.bytes;
		#else
		final output = cpp.Pointer.arrayElem(data, 0).raw;
		#end
		if (!Stage3DWgpuLayerAbi.read(frame.state, layer, output, pixels.length))
			throw new openfl.errors.Error("Unable to read the Stage3D color target.");
		return pixels;
	}

	public function composite(pass:FlightDesktopRenderPass, x:Int, y:Int, width:Int, height:Int):Bool
	{
		return layer == null || (pass.owner == frame && pass.handle != null && Stage3DWgpuLayerAbi.composite(pass.handle, layer, x, y, width, height));
	}

	public function close():Void
	{
		if (layer == null) return;
		Stage3DWgpuLayerAbi.destroy(layer);
		layer = null;
	}
}

#if cpp
@:include("openfl_desktop_stage3d_wgpu.h")
#end
private extern class Stage3DWgpuLayerAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_layer_create") #else @:native("openfl_desktop_stage3d_wgpu_layer_create") #end
	static function create(state:WgpuRenderState, width:Int, height:Int):LayerHandle;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_layer_destroy") #else @:native("openfl_desktop_stage3d_wgpu_layer_destroy") #end
	static function destroy(layer:LayerHandle):Void;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_layer_clear") #else @:native("openfl_desktop_stage3d_wgpu_layer_clear") #end
	static function clear(state:WgpuRenderState, layer:LayerHandle, red:Float, green:Float, blue:Float, alpha:Float):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_layer_read") #else @:native("openfl_desktop_stage3d_wgpu_layer_read") #end
	static function read(state:WgpuRenderState, layer:LayerHandle, output:#if hl hl.Bytes #else cpp.RawPointer<cpp.UInt8> #end, length:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_layer_composite") #else @:native("openfl_desktop_stage3d_wgpu_layer_composite") #end
	static function composite(pass:FlightDesktopRenderPassHandle, layer:LayerHandle, x:Int, y:Int, width:Int, height:Int):Bool;
}
#end
