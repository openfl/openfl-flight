package openfl.display3D._internal;

#if (openfl_flight_desktop_stage3d_wgpu_draw && openfl_flight_stage3d_wgpu_preview)
import flight.WgpuRenderState;
import haxe.io.Bytes;
import openfl.display._internal.FlightDesktopFrame;
import openfl.display._internal.SamplerState;
import openfl.display3D.Context3DBlendFactor;
import openfl.display3D.Context3DVertexBufferFormat;
#if openfl_flight_desktop_stage3d_wgpu_state
import openfl.display3D.Context3D;
import openfl.display3D.Context3DStencilAction;
#end
import openfl.display3D._internal.Stage3DWgpuProgram.Stage3DWgpuLinkedProgram;
import openfl.errors.IllegalOperationError;

#if (openfl_flight_stage3d_wgpu_stock && (hl || cpp))
private typedef DrawHandle = openfl.display3D._internal.Stage3DWgpuStock.StockDraw;
#else
#if hl
private typedef DrawHandle = hl.Bytes;
private typedef RegisterBytes = hl.Bytes;
#else
private typedef DrawHandle = cpp.Star<cpp.Void>;
private typedef RegisterBytes = cpp.RawConstPointer<cpp.UInt8>;
#end
#end

@:noCompletion
@:access(openfl.display._internal.FlightDesktopFrame)
@:access(openfl.display3D.Context3D)
class Stage3DWgpuDraw
{
	private var handle:DrawHandle;

	public function new(index:Stage3DWgpuBuffer, first:Int, count:Int)
	{
		handle = Stage3DWgpuDrawAbi.create(index.handle, first, count);
		if (handle == null) throw new IllegalOperationError("Invalid Winit Stage3D index range.");
	}

	public function setVertex(buffer:Stage3DWgpuBuffer, location:Int, offset:Int, stride:Int, format:Context3DVertexBufferFormat):Void
	{
		final encoding = switch (format)
		{
			case FLOAT_1: 1;
			case FLOAT_2: 2;
			case FLOAT_3: 3;
			case FLOAT_4: 4;
			case BYTES_4: 5;
			default: throw new IllegalOperationError("Invalid Winit Stage3D vertex format.");
		};
		if (!Stage3DWgpuDrawAbi.vertex(handle, buffer.handle, location, offset * 4, stride * 4, encoding))
			throw new IllegalOperationError("Invalid Winit Stage3D vertex binding.");
	}

	public function setTexture(texture:Stage3DWgpuTexture, state:SamplerState):Void
	{
		final wrap = state.wrap;
		final repeatU = wrap == REPEAT || wrap == REPEAT_U_CLAMP_V;
		final repeatV = wrap == REPEAT || wrap == CLAMP_U_REPEAT_V;
		#if openfl_flight_desktop_stage3d_wgpu_texture_levels
		final anisotropy = switch (state.filter)
		{
			case ANISOTROPIC2X: 2;
			case ANISOTROPIC4X: 4;
			case ANISOTROPIC8X: 8;
			case ANISOTROPIC16X: 16;
			default: 1;
		};
		final mipFilter = texture.prepareSampler(state.mipfilter);
		final applied = Stage3DWgpuDrawAbi.textureSampler(handle, texture.handle, repeatU, repeatV, state.filter != NEAREST, mipFilter, anisotropy);
		#else
		final applied = Stage3DWgpuDrawAbi.texture(handle, texture.handle, repeatU, repeatV, state.filter != NEAREST);
		#end
		if (!applied)
			throw new IllegalOperationError("Invalid Winit Stage3D texture binding.");
	}

	#if openfl_flight_desktop_stage3d_wgpu_state
	public function setState(context:Context3D):Void
	{
		var colorMask = 0;
		for (channel in 0...4)
			if (context.__colorMask[channel]) colorMask |= 1 << channel;
		final rect = context.__scissor;
		final scale = #if openfl_dpi_aware 1 #else context.__backBufferWantsBestResolution ? context.__stage.window.scale : 1 #end;
		if (!Stage3DWgpuDrawAbi.raster(handle, colorMask, cast context.__cull, rect != null,
			Std.int((rect?.x ?? 0) * scale), Std.int((rect?.y ?? 0) * scale),
			Std.int((rect?.width ?? 0) * scale), Std.int((rect?.height ?? 0) * scale)))
			throw new IllegalOperationError("Invalid Winit Stage3D raster state.");
		if (!Stage3DWgpuDrawAbi.depthStencil(handle, context.__depthMask, cast context.__depthMode, cast context.__stencilMode,
			context.__stencilReference, context.__stencilReadMask, context.__stencilWriteMask,
			stencilActions(context.__stencilFront), stencilActions(context.__stencilBack)))
			throw new IllegalOperationError("Invalid Winit Stage3D depth state.");
	}

	private static function stencilActions(state:{stencilFail:Context3DStencilAction, depthFail:Context3DStencilAction, pass:Context3DStencilAction}):Int
	{
		final keep:Int = cast Context3DStencilAction.KEEP;
		final fail:Int = state == null ? keep : cast state.stencilFail;
		final depthFail:Int = state == null ? keep : cast state.depthFail;
		final pass:Int = state == null ? keep : cast state.pass;
		return stencilAction(fail) | (stencilAction(depthFail) << 3) | (stencilAction(pass) << 6);
	}

	private static function stencilAction(action:Int):Int return action >= 0 && action <= 7 ? action : cast Context3DStencilAction.KEEP;
	#end

	public function submit(frame:FlightDesktopFrame, target:Stage3DWgpuLayer, program:Stage3DWgpuLinkedProgram,
		vertex:Array<Null<Float>>, fragment:Array<Null<Float>>, source:Context3DBlendFactor, destination:Context3DBlendFactor
		#if openfl_flight_desktop_stage3d_wgpu_batch , batch:Stage3DWgpuBatch #end):Void
	{
		#if openfl_flight_desktop_stage3d_wgpu_glsl
		if (program.shaderValues != null) vertex = fragment = program.shaderValues;
		#end
		final vertexRegisters = registerBytes(vertex);
		final fragmentRegisters = vertex == fragment ? vertexRegisters : registerBytes(fragment);
		#if (openfl_flight_stage3d_wgpu_stock && (hl || cpp))
		// The Haxe-only lane reads the register Bytes directly.
		final vertexPointer = vertexRegisters;
		final fragmentPointer = fragmentRegisters;
		#else
		final vertexData = vertexRegisters.getData();
		final fragmentData = fragmentRegisters.getData();
		#if hl
		final vertexPointer = vertexData.bytes;
		final fragmentPointer = fragmentData.bytes;
		#else
		final vertexPointer = cpp.Pointer.arrayElem(vertexData, 0).constRaw;
		final fragmentPointer = cpp.Pointer.arrayElem(fragmentData, 0).constRaw;
		#end
		#end
		final submitted = #if openfl_flight_desktop_stage3d_wgpu_batch
			Stage3DWgpuDrawAbi.batchDraw(frame.state, batch.handle, target.layer, program.handle, handle, vertexPointer, vertexRegisters.length,
				fragmentPointer, fragmentRegisters.length, cast source, cast destination);
		#else
			Stage3DWgpuDrawAbi.submit(frame.state, target.layer, program.handle, handle, vertexPointer, vertexRegisters.length,
				fragmentPointer, fragmentRegisters.length, cast source, cast destination);
		#end
		if (!submitted)
			throw new IllegalOperationError("Unable to submit the Winit Stage3D draw.");
	}

	public function close():Void
	{
		if (handle == null) return;
		Stage3DWgpuDrawAbi.destroy(handle);
		handle = null;
	}

	private static function registerBytes(registers:Array<Null<Float>>):Bytes
	{
		final data = Bytes.alloc(Std.int(Math.max(1, registers.length)) * 4);
		for (index in 0...registers.length) data.setFloat(index * 4, registers[index] ?? 0);
		return data;
	}
}

#if (openfl_flight_stage3d_wgpu_stock && (hl || cpp))
private typedef Stage3DWgpuDrawAbi = openfl.display3D._internal.Stage3DWgpuStock.StockDrawAbi;
#else
#if cpp
@:include("openfl_desktop_stage3d_wgpu.h")
#end
private extern class Stage3DWgpuDrawAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_draw_create") #else @:native("openfl_desktop_stage3d_wgpu_draw_create") #end
	static function create(index:DrawHandle, first:Int, count:Int):DrawHandle;

	#if openfl_flight_desktop_stage3d_wgpu_state
	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_draw_raster") #else @:native("openfl_desktop_stage3d_wgpu_draw_raster") #end
	static function raster(draw:DrawHandle, colorMask:Int, cull:Int, scissor:Bool, x:Int, y:Int, width:Int, height:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_draw_depth_stencil") #else @:native("openfl_desktop_stage3d_wgpu_draw_depth_stencil") #end
	static function depthStencil(draw:DrawHandle, depthWrite:Bool, depthCompare:Int, stencilCompare:Int, reference:Int, readMask:Int, writeMask:Int,
		frontActions:Int, backActions:Int):Bool;
	#end

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_draw_vertex") #else @:native("openfl_desktop_stage3d_wgpu_draw_vertex") #end
	static function vertex(draw:DrawHandle, buffer:DrawHandle, location:Int, offset:Int, stride:Int, format:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_draw_texture") #else @:native("openfl_desktop_stage3d_wgpu_draw_texture") #end
	static function texture(draw:DrawHandle, texture:DrawHandle, repeatU:Bool, repeatV:Bool, linear:Bool):Bool;

	#if openfl_flight_desktop_stage3d_wgpu_texture_levels
	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_draw_texture_sampler") #else @:native("openfl_desktop_stage3d_wgpu_draw_texture_sampler") #end
	static function textureSampler(draw:DrawHandle, texture:DrawHandle, repeatU:Bool, repeatV:Bool, linear:Bool, mipFilter:Int, anisotropy:Int):Bool;
	#end

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_draw_submit") #else @:native("openfl_desktop_stage3d_wgpu_draw_submit") #end
	static function submit(state:WgpuRenderState, target:DrawHandle, program:DrawHandle, draw:DrawHandle,
		vertex:RegisterBytes, vertexLength:Int, fragment:RegisterBytes, fragmentLength:Int, source:Int, destination:Int):Bool;

	#if openfl_flight_desktop_stage3d_wgpu_batch
	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_batch_draw") #else @:native("openfl_desktop_stage3d_wgpu_batch_draw") #end
	static function batchDraw(state:WgpuRenderState, batch:DrawHandle, target:DrawHandle, program:DrawHandle, draw:DrawHandle,
		vertex:RegisterBytes, vertexLength:Int, fragment:RegisterBytes, fragmentLength:Int, source:Int, destination:Int):Bool;
	#end

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_draw_destroy") #else @:native("openfl_desktop_stage3d_wgpu_draw_destroy") #end
	static function destroy(draw:DrawHandle):Void;
}
#end
#end
