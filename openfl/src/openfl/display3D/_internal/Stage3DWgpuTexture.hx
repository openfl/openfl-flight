package openfl.display3D._internal;

#if (openfl_flight_desktop_stage3d_wgpu_buffers && openfl_flight_stage3d_wgpu_preview)
import flight.WgpuRenderState;
import haxe.io.Bytes;
import openfl.display._internal.FlightDesktopFrame;
import openfl.display3D._internal.Stage3DGL.NativeArrayBufferView;
import openfl.display3D._internal.Stage3DGL.UInt8Array;
import openfl.errors.Error;
#if openfl_flight_desktop_stage3d_wgpu_texture_levels
import haxe.io.BytesBuffer;
import openfl.display3D.Context3DMipFilter;
import openfl.errors.IllegalOperationError;
import openfl.errors.RangeError;
import openfl.utils.ByteArray;
import openfl.utils._internal.ArrayBufferView;
#end

#if (openfl_flight_stage3d_wgpu_stock && (hl || cpp))
private typedef TextureHandle = openfl.display3D._internal.Stage3DWgpuStock.StockTexture;
private typedef PixelPointer = openfl.display._internal.FlightRaw.ConstData;
#else
#if hl
private typedef TextureHandle = hl.Bytes;
private typedef PixelPointer = hl.Bytes;
#else
private typedef TextureHandle = cpp.Star<cpp.Void>;
private typedef PixelPointer = cpp.RawConstPointer<cpp.UInt8>;
#end
#end

@:noCompletion
@:access(openfl.display._internal.FlightDesktopFrame)
class Stage3DWgpuTexture
{
	@:allow(openfl.display3D._internal.Stage3DWgpuDraw)
	private var handle:TextureHandle;
	private final beforeWrite:Void->Void;
	#if openfl_flight_desktop_stage3d_wgpu_state
	private var renderLayers:Array<Stage3DWgpuLayer> = [];
	#end
	#if openfl_flight_desktop_stage3d_wgpu_texture_levels
	private final frame:FlightDesktopFrame;
	private final width:Int;
	private final height:Int;
	public final cube:Bool;
	private final mipmaps:Bool;
	private var baseFaces = 0;
	private var explicitMips = false;
	private var generatedMips = false;
	private var compressed = false;
	#end

	public function new(frame:FlightDesktopFrame, width:Int, height:Int, cube:Bool = false, mipmaps:Bool = true, ?beforeWrite:Void->Void)
	{
		this.beforeWrite = beforeWrite;
		#if openfl_flight_desktop_stage3d_wgpu_texture_levels
		this.frame = frame;
		this.width = width;
		this.height = height;
		this.cube = cube;
		this.mipmaps = mipmaps;
		handle = createStorage();
		#else
		handle = Stage3DWgpuTextureAbi.create(frame.state, width, height);
		if (handle == null) throw new Error("Unable to allocate a Winit Stage3D texture.");
		#end
	}

	public function uploadBitmap(pixels:UInt8Array, side:Int = 0, level:Int = 0):Void
	{
		if (handle == null || pixels.length == 0) return;
		final view:NativeArrayBufferView = #if (!lime_flight && lime) pixels #else pixels.view #end;
		#if openfl_flight_desktop_stage3d_wgpu_texture_levels
		uploadLevel(view, side, level, false);
		#else
		final storage:Bytes = view.buffer;
		if (!Stage3DWgpuTextureAbi.upload(handle, pointer(storage, view.byteOffset), view.byteLength))
			throw new Error("Invalid Winit Stage3D texture pixels.");
		#end
	}

	#if openfl_flight_desktop_stage3d_wgpu_texture_levels
	public function uploadRaw(data:ArrayBufferView, side:Int = 0, level:Int = 0):Void
	{
		if (handle != null && data != null) uploadLevel(cast data, side, level, true);
	}

	public function prepareSampler(mipFilter:Context3DMipFilter):Int
	{
		if (!mipmaps || mipFilter == MIPNONE) return 0;
		final completeBase = cube ? baseFaces == 0x3F : baseFaces != 0;
		if (completeBase && !explicitMips && !generatedMips && (width > 1 || height > 1))
		{
			if (beforeWrite != null) beforeWrite();
			if (!Stage3DWgpuTextureAbi.generateMipmaps(frame.state, handle)) throw new Error("Unable to generate Winit Stage3D mipmaps.");
			generatedMips = true;
		}
		return mipFilter == MIPLINEAR ? 2 : 1;
	}

	public function uploadATF(data:ByteArray, offset:UInt):Void
	{
		final reader = new ATFReader(data, offset);
		final alpha = reader.readHeader(width, height, cube);
		final faces:Array<Array<Bytes>> = [for (face in 0...(cube ? 6 : 1)) []];
		var levels = 0;
		reader.readTextures((side, level, format, _, _, bytes) -> {
			if (format != DXT) return;
			faces[side][level] = bytes;
			if (level >= levels) levels = level + 1;
		});
		if (levels == 0 || !Stage3DWgpuTextureAbi.supportsBc(frame.state, alpha))
		{
			replaceStorage(createStorage());
			baseFaces = 0;
			explicitMips = generatedMips = compressed = false;
			return;
		}
		final payload = new BytesBuffer();
		for (face in faces)
			for (level in 0...levels)
			{
				final block = face[level];
				final blocksWide = ((width >> level) + 3) >> 2;
				final blocksHigh = ((height >> level) + 3) >> 2;
				if (block == null || block.length != Std.int(Math.max(1, blocksWide)) * Std.int(Math.max(1, blocksHigh)) * (alpha ? 16 : 8))
					throw new IllegalOperationError("Invalid Winit Stage3D compressed texture block.");
				payload.add(block);
			}
		final bytes = payload.getBytes();
		if (beforeWrite != null) beforeWrite();
		if (!Stage3DWgpuTextureAbi.uploadBc(frame.state, handle, pointer(bytes, 0), bytes.length, levels, alpha))
			throw new IllegalOperationError("Unable to upload the Winit Stage3D compressed texture.");
		#if openfl_flight_desktop_stage3d_wgpu_state
		closeRenderLayers();
		#end
		baseFaces = cube ? 0x3F : 1;
		explicitMips = compressed = true;
		generatedMips = false;
	}

	private function createStorage():TextureHandle
	{
		final created = Stage3DWgpuTextureAbi.createStorage(frame.state, width, height, cube, mipmaps);
		if (created == null) throw new Error("Unable to allocate a Winit Stage3D texture.");
		return created;
	}

	private function replaceStorage(texture:TextureHandle):Void
	{
		#if openfl_flight_desktop_stage3d_wgpu_state
		closeRenderLayers();
		#end
		Stage3DWgpuTextureAbi.destroy(handle);
		handle = texture;
	}

	private function uploadLevel(view:NativeArrayBufferView, side:Int, level:Int, bgra:Bool):Void
	{
		final storage:Bytes = view.buffer;
		final source = view.byteLength == 0 ? null : pointer(storage, view.byteOffset);
		var target = handle;
		if (compressed) target = createStorage();
		if (beforeWrite != null) beforeWrite();
		if (!Stage3DWgpuTextureAbi.uploadLevel(target, source, view.byteLength, side, level, bgra))
		{
			if (compressed) Stage3DWgpuTextureAbi.destroy(target);
			throw new RangeError("Bad Input Size");
		}
		if (compressed)
		{
			replaceStorage(target);
			baseFaces = 0;
			explicitMips = compressed = false;
		}
		if (level == 0)
		{
			baseFaces |= 1 << side;
			generatedMips = false;
		}
		else explicitMips = true;
	}
	#end

	#if openfl_flight_desktop_stage3d_wgpu_state
	public function renderable():Bool return handle != null && !compressed;

	public function renderLayer(side:Int, depthStencil:Bool):Stage3DWgpuLayer
	{
		if (!renderable()) throw new Error("The render texture has no renderable storage.");
		final index = side * 2 + (depthStencil ? 1 : 0);
		var layer = renderLayers[index];
		if (layer == null) renderLayers[index] = layer = new Stage3DWgpuLayer(frame, width, height, 0, depthStencil, this, side);
		return layer;
	}

	public function markRendered():Void
	{
		// Cube storage already reserves all faces before the first render.
		baseFaces = cube ? 0x3F : 1;
		generatedMips = false;
	}

	private function closeRenderLayers():Void
	{
		for (layer in renderLayers) layer?.close();
		renderLayers.resize(0);
	}
	#end

	private static function pointer(bytes:Bytes, offset:Int):PixelPointer
	{
		final data = bytes.getData();
		return #if hl data.bytes.offset(offset) #else cpp.Pointer.arrayElem(data, offset).constRaw #end;
	}

	public function close():Void
	{
		if (handle == null) return;
		#if openfl_flight_desktop_stage3d_wgpu_state
		closeRenderLayers();
		#end
		Stage3DWgpuTextureAbi.destroy(handle);
		handle = null;
	}
}

#if (openfl_flight_stage3d_wgpu_stock && (hl || cpp))
private typedef Stage3DWgpuTextureAbi = openfl.display3D._internal.Stage3DWgpuStock.StockTextureAbi;
#else
#if cpp
@:include("openfl_desktop_stage3d_wgpu.h")
#end
private extern class Stage3DWgpuTextureAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_texture_create") #else @:native("openfl_desktop_stage3d_wgpu_texture_create") #end
	static function create(state:WgpuRenderState, width:Int, height:Int):TextureHandle;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_texture_upload") #else @:native("openfl_desktop_stage3d_wgpu_texture_upload") #end
	static function upload(texture:TextureHandle, bytes:PixelPointer, length:Int):Bool;

	#if openfl_flight_desktop_stage3d_wgpu_texture_levels
	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_texture_create_storage") #else @:native("openfl_desktop_stage3d_wgpu_texture_create_storage") #end
	static function createStorage(state:WgpuRenderState, width:Int, height:Int, cube:Bool, mipmaps:Bool):TextureHandle;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_texture_upload_level") #else @:native("openfl_desktop_stage3d_wgpu_texture_upload_level") #end
	static function uploadLevel(texture:TextureHandle, bytes:PixelPointer, length:Int, side:Int, level:Int, bgra:Bool):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_texture_mipmaps") #else @:native("openfl_desktop_stage3d_wgpu_texture_mipmaps") #end
	static function generateMipmaps(state:WgpuRenderState, texture:TextureHandle):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_texture_bc_supported") #else @:native("openfl_desktop_stage3d_wgpu_texture_bc_supported") #end
	static function supportsBc(state:WgpuRenderState, alpha:Bool):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_texture_upload_bc") #else @:native("openfl_desktop_stage3d_wgpu_texture_upload_bc") #end
	static function uploadBc(state:WgpuRenderState, texture:TextureHandle, bytes:PixelPointer, length:Int, levels:Int, alpha:Bool):Bool;
	#end

	#if hl @:hlNative("flight", "openfl_desktop_stage3d_wgpu_texture_destroy") #else @:native("openfl_desktop_stage3d_wgpu_texture_destroy") #end
	static function destroy(texture:TextureHandle):Void;
}
#end
#end
