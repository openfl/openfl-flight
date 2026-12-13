package openfl.display3D._internal;

#if openfl_flight_desktop_stage3d_wgpu_composition
import haxe.io.Bytes;
import openfl.display._internal.FlightDesktopFrame;

/** Keeps the current drawing target separate from the last presented texture. **/
@:noCompletion
class Stage3DWgpuBuffers
{
	public var front(default, null):Stage3DWgpuLayer;
	@:allow(openfl.display3D._internal.Stage3DWgpuContext) private var back:Stage3DWgpuLayer;
	private var spare:Stage3DWgpuLayer;
	private var colorCleared = false;

	public function new(frame:FlightDesktopFrame, width:Int, height:Int)
	{
		back = new Stage3DWgpuLayer(frame, width, height);
		try
		{
			spare = new Stage3DWgpuLayer(frame, width, height);
		}
		catch (error:haxe.Exception)
		{
			back.close();
			throw error;
		}
	}

	public function clear(red:Float, green:Float, blue:Float, alpha:Float):Void
	{
		if (back == null) return;
		back.clear(red, green, blue, alpha);
		colorCleared = true;
	}

	public function present():Void
	{
		if (back == null) return;
		if (!colorCleared) back.clear(0, 0, 0, 0);
		front = back;
		back = spare;
		spare = front;
		colorCleared = false;
	}

	public function readBack():Bytes return back?.readPixels();

	#if openfl_flight_desktop_stage3d_wgpu_target
	public function readRegion(x:Int, y:Int, width:Int, height:Int):Bytes return back?.readPixels(x, y, width, height);
	#end

	public function close():Void
	{
		back?.close();
		spare?.close();
		front = back = spare = null;
	}
}
#end
