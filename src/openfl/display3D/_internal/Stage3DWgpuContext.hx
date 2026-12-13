package openfl.display3D._internal;

#if (openfl_flight_desktop_stage3d_wgpu_target && openfl_flight_stage3d_wgpu_preview)
import haxe.io.Bytes;
import openfl.display._internal.FlightDesktopFrame;
import openfl.display._internal.FlightDesktopFrame.FlightDesktopRenderPass;

/** Owns the drawing and presentation buffers for one Winit Stage3D context. **/
@:noCompletion
class Stage3DWgpuContext
{
	public final maxSize:Int;
	@:allow(openfl.display3D.Program3D) private final frame:FlightDesktopFrame;
	private var drawing:Stage3DWgpuBuffers;
	private var retained:Stage3DWgpuBuffers;
	private var drawingScale:Float = 1;
	private var retainedScale:Float = 1;

	public function new(frame:FlightDesktopFrame)
	{
		this.frame = frame;
		maxSize = Stage3DWgpuLayer.maxSize(frame);
	}

	public function configure(width:Int, height:Int, scale:Float):Void
	{
		final next = width > 0 && height > 0 ? new Stage3DWgpuBuffers(frame, width, height) : null;
		if (drawing?.front != null && next != null)
		{
			retained = drawing;
			retainedScale = drawingScale;
		}
		else drawing?.close();
		if (next == null)
		{
			retained?.close();
			retained = null;
		}
		drawing = next;
		drawingScale = scale;
	}

	public function setScale(scale:Float):Void drawingScale = scale;

	public function clear(red:Float, green:Float, blue:Float, alpha:Float):Void
	{
		drawing?.clear(red, green, blue, alpha);
	}

	public function present():Void
	{
		drawing?.present();
		retained?.close();
		retained = null;
	}

	public function readRegion(x:Int, y:Int, width:Int, height:Int):Bytes
	{
		return drawing?.readRegion(x, y, width, height);
	}

	public function composite(pass:FlightDesktopRenderPass, x:Int, y:Int):Bool
	{
		final current = drawing?.front;
		final front = current ?? retained?.front;
		final scale = current == null ? retainedScale : drawingScale;
		return front == null || front.composite(pass, x, y, Std.int(front.width * scale), Std.int(front.height * scale));
	}

	public function close():Void
	{
		drawing?.close();
		retained?.close();
		drawing = retained = null;
	}
}
#end
