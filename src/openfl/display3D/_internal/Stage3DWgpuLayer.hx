package openfl.display3D._internal;

#if openfl_flight_desktop_stage3d_wgpu_composition
import flight.WgpuRenderState;
import haxe.io.Bytes;
import openfl.display._internal.FlightDesktopFrame;
import openfl.display._internal.FlightDesktopFrame.FlightDesktopRenderPass;
import openfl.display._internal.FlightDesktopFrame.FlightDesktopRenderPassHandle;
import openfl.display3D.Context3DClearMask;

#if (openfl_flight_stage3d_wgpu_stock && (hl || cpp))
private typedef LayerHandle = openfl.display3D._internal.Stage3DWgpuStock.StockLayer;
#else
#if hl
private typedef LayerHandle = hl.Bytes;
#else
private typedef LayerHandle = cpp.Star<cpp.Void>;
#end
#end

/** Owns a color target and lends its texture to the desktop composition pass. **/
@:noCompletion
@:access(openfl.display._internal.FlightDesktopFrame)
class Stage3DWgpuLayer
{
	public final width:Int;
	public final height:Int;
	private final frame:FlightDesktopFrame;
	@:allow(openfl.display3D._internal.Stage3DWgpuDraw) private var layer:LayerHandle;

	public function new(frame:FlightDesktopFrame, width:Int, height:Int, samples:Int = 0, depthStencil:Bool = false
			#if (openfl_flight_desktop_stage3d_wgpu_state && openfl_flight_stage3d_wgpu_preview) , ?texture:Stage3DWgpuTexture, side:Int = 0 #end)
	{
		this.frame = frame;
		this.width = width;
		this.height = height;
		#if openfl_flight_desktop_stage3d_wgpu_state
		#if openfl_flight_stage3d_wgpu_preview
		if (texture != null) layer = Stage3DWgpuLayerAbi.createTexture(frame.state, @:privateAccess texture.handle, side, depthStencil);
		else
		#end
		layer = Stage3DWgpuLayerAbi.createConfigured(frame.state, width, height, samples, depthStencil);
		#else
		layer = Stage3DWgpuLayerAbi.create(frame.state, width, height);
		#end
		if (layer == null) throw new openfl.errors.Error("Unable to allocate a Stage3D color target.");
	}

	public function clear(red:Float, green:Float, blue:Float, alpha:Float, depth:Float = 1, stencil:UInt = 0,
			mask:UInt = Context3DClearMask.COLOR
			#if (openfl_flight_desktop_stage3d_wgpu_batch && openfl_flight_stage3d_wgpu_preview) , ?batch:Stage3DWgpuBatch #end):Void
	{
		if (layer == null || mask == 0) return;
		final cleared = #if openfl_flight_desktop_stage3d_wgpu_state
			#if (openfl_flight_desktop_stage3d_wgpu_batch && openfl_flight_stage3d_wgpu_preview)
			batch != null ? Stage3DWgpuLayerAbi.batchClear(frame.state, batch.handle, layer, red, green, blue, alpha, depth, stencil, mask) :
			#end
			Stage3DWgpuLayerAbi.clearMasked(frame.state, layer, red, green, blue, alpha, depth, stencil, mask);
		#else
			(mask & Context3DClearMask.COLOR) == 0 || Stage3DWgpuLayerAbi.clear(frame.state, layer, red, green, blue, alpha);
		#end
		if (!cleared)
			throw new openfl.errors.Error("Unable to clear the Stage3D color target.");
	}

	public function readPixels(#if openfl_flight_desktop_stage3d_wgpu_target x:Int = 0, y:Int = 0, ?readWidth:Int, ?readHeight:Int
			#if (openfl_flight_desktop_stage3d_wgpu_batch && openfl_flight_stage3d_wgpu_preview) , ?batch:Stage3DWgpuBatch #end #end):Bytes
	{
		if (layer == null) return null;
		#if openfl_flight_desktop_stage3d_wgpu_target
		readWidth = readWidth ?? width - x;
		readHeight = readHeight ?? height - y;
		if (x < 0 || y < 0 || readWidth <= 0 || readHeight <= 0 || readWidth > width - x || readHeight > height - y)
			throw new openfl.errors.Error("Invalid Stage3D readback region.");
		final pixels = Bytes.alloc(readWidth * readHeight * 4);
		#else
		final pixels = Bytes.alloc(width * height * 4);
		#end
		final data = pixels.getData();
		#if hl
		final output = data.bytes;
		#else
		final output = cpp.Pointer.arrayElem(data, 0).raw;
		#end
		final read = #if openfl_flight_desktop_stage3d_wgpu_target
		#if (openfl_flight_desktop_stage3d_wgpu_batch && openfl_flight_stage3d_wgpu_preview)
		batch != null ? Stage3DWgpuLayerAbi.batchRead(frame.state, batch.handle, layer, x, y, readWidth, readHeight, output, pixels.length) :
		#end
		Stage3DWgpuLayerAbi.readRegion(frame.state, layer, x, y, readWidth, readHeight, output, pixels.length);
		#else
		Stage3DWgpuLayerAbi.read(frame.state, layer, output, pixels.length);
		#end
		if (!read)
			throw new openfl.errors.Error("Unable to read the Stage3D color target.");
		return pixels;
	}

	#if openfl_flight_desktop_stage3d_wgpu_target
	public static function maxSize(frame:FlightDesktopFrame):Int return Stage3DWgpuLayerAbi.maxSize(frame.state);
	#end

	public function composite(pass:FlightDesktopRenderPass, x:Int, y:Int, width:Int, height:Int):Bool
	{
		return layer == null || (pass.owner == frame && pass.handle != null && Stage3DWgpuLayerAbi.composite(pass.handle, layer, x, y, width, height));
	}

	#if (openfl_flight_stage3d_wgpu_stock && (hl || cpp))
	public function flush():Bool return layer == null || layer.flush();
	#end

	public function close():Void
	{
		if (layer == null) return;
		Stage3DWgpuLayerAbi.destroy(layer);
		layer = null;
	}
}

#if (openfl_flight_stage3d_wgpu_stock && (hl || cpp))
private typedef Stage3DWgpuLayerAbi = openfl.display3D._internal.Stage3DWgpuStock.StockLayerAbi;
#else
#if cpp
@:include("openfl_desktop_stage3d_wgpu.h")
#end
private extern class Stage3DWgpuLayerAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_layer_create") #else @:native("openfl_desktop_stage3d_wgpu_layer_create") #end
	static function create(state:WgpuRenderState, width:Int, height:Int):LayerHandle;

	#if openfl_flight_desktop_stage3d_wgpu_state
	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_layer_create_configured") #else @:native("openfl_desktop_stage3d_wgpu_layer_create_configured") #end
	static function createConfigured(state:WgpuRenderState, width:Int, height:Int, samples:Int, depthStencil:Bool):LayerHandle;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_layer_create_texture") #else @:native("openfl_desktop_stage3d_wgpu_layer_create_texture") #end
	static function createTexture(state:WgpuRenderState, texture:LayerHandle, side:Int, depthStencil:Bool):LayerHandle;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_layer_clear_masked") #else @:native("openfl_desktop_stage3d_wgpu_layer_clear_masked") #end
	static function clearMasked(state:WgpuRenderState, layer:LayerHandle, red:Float, green:Float, blue:Float, alpha:Float,
		depth:Float, stencil:Int, mask:Int):Bool;
	#end

	#if (openfl_flight_desktop_stage3d_wgpu_batch && openfl_flight_stage3d_wgpu_preview)
	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_batch_clear") #else @:native("openfl_desktop_stage3d_wgpu_batch_clear") #end
	static function batchClear(state:WgpuRenderState, batch:LayerHandle, layer:LayerHandle, red:Float, green:Float, blue:Float, alpha:Float,
		depth:Float, stencil:Int, mask:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_batch_read") #else @:native("openfl_desktop_stage3d_wgpu_batch_read") #end
	static function batchRead(state:WgpuRenderState, batch:LayerHandle, layer:LayerHandle, x:Int, y:Int, width:Int, height:Int,
		output:#if hl hl.Bytes #else cpp.RawPointer<cpp.UInt8> #end, length:Int):Bool;
	#end

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_layer_destroy") #else @:native("openfl_desktop_stage3d_wgpu_layer_destroy") #end
	static function destroy(layer:LayerHandle):Void;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_layer_clear") #else @:native("openfl_desktop_stage3d_wgpu_layer_clear") #end
	static function clear(state:WgpuRenderState, layer:LayerHandle, red:Float, green:Float, blue:Float, alpha:Float):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_layer_read") #else @:native("openfl_desktop_stage3d_wgpu_layer_read") #end
	static function read(state:WgpuRenderState, layer:LayerHandle, output:#if hl hl.Bytes #else cpp.RawPointer<cpp.UInt8> #end, length:Int):Bool;

	#if openfl_flight_desktop_stage3d_wgpu_target
	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_color_limit") #else @:native("openfl_desktop_stage3d_wgpu_color_limit") #end
	static function maxSize(state:WgpuRenderState):Int;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_layer_read_region") #else @:native("openfl_desktop_stage3d_wgpu_layer_read_region") #end
	static function readRegion(state:WgpuRenderState, layer:LayerHandle, x:Int, y:Int, width:Int, height:Int,
		output:#if hl hl.Bytes #else cpp.RawPointer<cpp.UInt8> #end, length:Int):Bool;
	#end

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_layer_composite") #else @:native("openfl_desktop_stage3d_wgpu_layer_composite") #end
	static function composite(pass:FlightDesktopRenderPassHandle, layer:LayerHandle, x:Int, y:Int, width:Int, height:Int):Bool;
}
#end
#end
