package openfl.display3D._internal;

#if (openfl_flight_desktop_stage3d_wgpu_target && openfl_flight_stage3d_wgpu_preview)
import haxe.io.Bytes;
import openfl.display._internal.FlightDesktopFrame;
import openfl.display._internal.FlightDesktopFrame.FlightDesktopRenderPass;
#if openfl_flight_desktop_stage3d_wgpu_batch
import openfl.display3D._internal.Stage3DWgpuBatch.Stage3DWgpuCommandStats;
#end
#if openfl_flight_desktop_stage3d_wgpu_texture_levels
import openfl.display3D._internal.Stage3DGL.UInt8Array;
#end

/** Owns the drawing and presentation buffers for one Winit Stage3D context. **/
@:noCompletion
class Stage3DWgpuContext
{
	public final maxSize:Int;
	@:allow(openfl.display3D.Program3D)
	@:allow(openfl.display3D.VertexBuffer3D)
	@:allow(openfl.display3D.IndexBuffer3D)
	@:allow(openfl.display3D.textures.TextureBase)
	private final frame:FlightDesktopFrame;
	private var drawing:Stage3DWgpuBuffers;
	private var retained:Stage3DWgpuBuffers;
	private var drawingScale:Float = 1;
	private var retainedScale:Float = 1;
	#if openfl_flight_desktop_stage3d_wgpu_batch
	private final batch:Stage3DWgpuBatch;
	#end
	#if openfl_flight_desktop_stage3d_wgpu_texture_levels
	private var empty2D:Stage3DWgpuTexture;
	private var emptyCube:Stage3DWgpuTexture;
	#end

	public function new(frame:FlightDesktopFrame)
	{
		this.frame = frame;
		maxSize = Stage3DWgpuLayer.maxSize(frame);
		#if openfl_flight_desktop_stage3d_wgpu_batch
		batch = new Stage3DWgpuBatch(frame);
		#end
	}

	public function configure(width:Int, height:Int, scale:Float, samples:Int = 0, depthStencil:Bool = false):Void
	{
		final next = width > 0 && height > 0 ? new Stage3DWgpuBuffers(frame, width, height, samples, depthStencil) : null;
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

	public function flushCommands():Void
	{
		#if openfl_flight_desktop_stage3d_wgpu_batch
		batch.flush();
		#end
		#if (openfl_flight_stage3d_wgpu_stock && (hl || cpp))
		// Uploads reach the GPU queue at once, so draws recorded before them must be submitted first.
		if (drawing?.back != null && !drawing.back.flush()) throw new openfl.errors.Error("Unable to draw the Stage3D color target.");
		#end
	}

	#if openfl_flight_desktop_stage3d_wgpu_batch
	public function commandStats():Stage3DWgpuCommandStats return batch.stats();
	#end

	public function clear(red:Float, green:Float, blue:Float, alpha:Float, depth:Float, stencil:UInt, mask:UInt,
			?target:Stage3DWgpuLayer):Void
	{
		if (target == null) drawing?.clear(red, green, blue, alpha, depth, stencil, mask #if openfl_flight_desktop_stage3d_wgpu_batch , batch #end);
		else target.clear(red, green, blue, alpha, depth, stencil, mask #if openfl_flight_desktop_stage3d_wgpu_batch , batch #end);
	}

	public function present():Void
	{
		drawing?.present(#if openfl_flight_desktop_stage3d_wgpu_batch batch #end);
		#if !openfl_flight_desktop_stage3d_wgpu_frame_batch
		flushCommands();
		#end
		retained?.close();
		retained = null;
	}

	public function readRegion(x:Int, y:Int, width:Int, height:Int):Bytes
	{
		return drawing?.readRegion(x, y, width, height #if openfl_flight_desktop_stage3d_wgpu_batch , batch #end);
	}

	#if openfl_flight_desktop_stage3d_wgpu_draw
	@:allow(openfl.display3D.Context3D)
	private function submit(draw:Stage3DWgpuDraw, program:Stage3DWgpuProgram.Stage3DWgpuLinkedProgram,
		vertex:Array<Null<Float>>, fragment:Array<Null<Float>>, blend:{source:openfl.display3D.Context3DBlendFactor, destination:openfl.display3D.Context3DBlendFactor},
		?target:Stage3DWgpuLayer):Void
	{
		final layer = target ?? drawing?.back;
		if (layer != null) draw.submit(frame, layer, program, vertex, fragment, blend?.source ?? ONE, blend?.destination ?? ZERO
			#if openfl_flight_desktop_stage3d_wgpu_batch , batch #end);
	}
	#end

	#if openfl_flight_desktop_stage3d_wgpu_texture_levels
	@:allow(openfl.display3D.Context3D)
	private function emptyTexture(cube:Bool):Stage3DWgpuTexture
	{
		final cached = cube ? emptyCube : empty2D;
		if (cached != null) return cached;
		final texture = new Stage3DWgpuTexture(frame, 1, 1, cube, false);
		final pixel = new UInt8Array(4);
		pixel[3] = 255;
		try
		{
			for (side in 0...(cube ? 6 : 1)) texture.uploadBitmap(pixel, side);
		}
		catch (error:Dynamic)
		{
			texture.close();
			throw error;
		}
		if (cube) emptyCube = texture;
		else empty2D = texture;
		return texture;
	}
	#end

	public function composite(pass:FlightDesktopRenderPass, x:Int, y:Int, visible:Bool = true):Bool
	{
		#if openfl_flight_desktop_stage3d_wgpu_frame_batch
		if (!batch.prepend(pass)) return false;
		#end
		if (!visible) return true;
		final current = drawing?.front;
		final front = current ?? retained?.front;
		final scale = current == null ? retainedScale : drawingScale;
		return front == null || front.composite(pass, x, y, Std.int(front.width * scale), Std.int(front.height * scale));
	}

	public function close():Void
	{
		#if openfl_flight_desktop_stage3d_wgpu_batch
		batch.close();
		#end
		drawing?.close();
		retained?.close();
		drawing = retained = null;
		#if openfl_flight_desktop_stage3d_wgpu_texture_levels
		empty2D?.close();
		emptyCube?.close();
		empty2D = emptyCube = null;
		#end
	}
}
#end
