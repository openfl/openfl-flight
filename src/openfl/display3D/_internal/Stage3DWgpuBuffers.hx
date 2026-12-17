package openfl.display3D._internal;

#if openfl_flight_desktop_stage3d_wgpu_composition
import haxe.io.Bytes;
import openfl.display._internal.FlightDesktopFrame;
import openfl.display3D.Context3DClearMask;

/** Keeps the current drawing target separate from the last presented texture. **/
@:noCompletion
class Stage3DWgpuBuffers
{
	public var front(default, null):Stage3DWgpuLayer;
	@:allow(openfl.display3D._internal.Stage3DWgpuContext) private var back:Stage3DWgpuLayer;
	private var spare:Stage3DWgpuLayer;
	private var colorCleared = false;

	public function new(frame:FlightDesktopFrame, width:Int, height:Int, samples:Int = 0, depthStencil:Bool = false)
	{
		back = new Stage3DWgpuLayer(frame, width, height, samples, depthStencil);
		try
		{
			spare = new Stage3DWgpuLayer(frame, width, height, samples, depthStencil);
		}
		catch (error:haxe.Exception)
		{
			back.close();
			throw error;
		}
	}

	public function clear(red:Float, green:Float, blue:Float, alpha:Float, depth:Float = 1, stencil:UInt = 0,
			mask:UInt = Context3DClearMask.COLOR
			#if (openfl_flight_desktop_stage3d_wgpu_batch && openfl_flight_stage3d_wgpu_preview) , ?batch:Stage3DWgpuBatch #end):Void
	{
		if (back == null) return;
		back.clear(red, green, blue, alpha, depth, stencil, mask
			#if (openfl_flight_desktop_stage3d_wgpu_batch && openfl_flight_stage3d_wgpu_preview) , batch #end);
		if ((mask & Context3DClearMask.COLOR) != 0) colorCleared = true;
	}

	public function present(#if (openfl_flight_desktop_stage3d_wgpu_batch && openfl_flight_stage3d_wgpu_preview) ?batch:Stage3DWgpuBatch #end):Void
	{
		if (back == null) return;
		if (!colorCleared) back.clear(0, 0, 0, 0
			#if (openfl_flight_desktop_stage3d_wgpu_batch && openfl_flight_stage3d_wgpu_preview) , 1, 0, Context3DClearMask.COLOR, batch #end);
		#if (openfl_flight_stage3d_wgpu_stock && (hl || cpp))
		// The stock path records into a Flight pass only here: C cannot open one inside the frame pass.
		if (!back.flush()) throw new openfl.errors.Error("Unable to draw the Stage3D color target.");
		#end
		front = back;
		back = spare;
		spare = front;
		colorCleared = false;
	}

	public function readBack():Bytes return back?.readPixels();

	#if openfl_flight_desktop_stage3d_wgpu_target
	public function readRegion(x:Int, y:Int, width:Int, height:Int
		#if (openfl_flight_desktop_stage3d_wgpu_batch && openfl_flight_stage3d_wgpu_preview) , ?batch:Stage3DWgpuBatch #end):Bytes
		return back?.readPixels(x, y, width, height #if (openfl_flight_desktop_stage3d_wgpu_batch && openfl_flight_stage3d_wgpu_preview) , batch #end);
	#end

	public function close():Void
	{
		back?.close();
		spare?.close();
		front = back = spare = null;
	}
}
#end
