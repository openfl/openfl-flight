package openfl.display._internal;

#if (hl || cpp)
import haxe.io.Bytes;

#if cpp
/**
	A Flight C pointer that hxcpp can store in `Array`, `Map`, anonymous objects and reflective fields,
	which a raw `void *` cannot be. It holds the address as a boxed integer. Equality compares
	addresses, and a null pointer is `null`.
**/
abstract Handle(Dynamic)
{
	public static inline function fromStar(value:cpp.Star<cpp.Void>):Handle
		return value == null ? null : cast(untyped __cpp__("(::cpp::Int64)(intptr_t)({0})", value) : cpp.Int64);

	public static inline function toStar(value:Handle):cpp.Star<cpp.Void>
		return untyped __cpp__("(void *)(intptr_t)(::cpp::Int64)({0})", (cast value : Dynamic));

	@:op(A == B) static inline function equals(a:Handle, b:Handle):Bool
		return toStar(a) == toStar(b);

	@:op(A != B) static inline function differs(a:Handle, b:Handle):Bool
		return toStar(a) != toStar(b);
}
#end

/** A Flight C pointer: `hl.Bytes` on HashLink, a boxed `void *` on hxcpp. **/
typedef Ptr = #if hl hl.Bytes #else Handle #end;

/** Bytes a caller lends to native code, read only or written. Not stored. **/
typedef ConstData = #if hl hl.Bytes #else cpp.RawConstPointer<cpp.UInt8> #end;

typedef MutableData = #if hl hl.Bytes #else cpp.RawPointer<cpp.UInt8> #end;

typedef WgpuBindGroup = #if hl hl.Abstract<"FlightWgpuBindGroup"> #else Handle #end;
typedef WgpuBindGroupDescriptor = #if hl hl.Abstract<"FlightWgpuBindGroupDescriptor"> #else Handle #end;
typedef WgpuBindGroupLayout = #if hl hl.Abstract<"FlightWgpuBindGroupLayout"> #else Handle #end;
typedef WgpuBindGroupLayoutDescriptor = #if hl hl.Abstract<"FlightWgpuBindGroupLayoutDescriptor"> #else Handle #end;
typedef WgpuBuffer = #if hl hl.Abstract<"FlightWgpuBuffer"> #else Handle #end;
typedef WgpuCustomDrawHandle = #if hl hl.Abstract<"FlightWgpuCustomDrawHandle"> #else Handle #end;
typedef WgpuCustomRenderTarget = #if hl hl.Abstract<"FlightWgpuCustomRenderTarget"> #else Handle #end;
typedef WgpuRenderPipeline = #if hl hl.Abstract<"FlightWgpuRenderPipeline"> #else Handle #end;
typedef WgpuSamplerDescriptor = #if hl hl.Abstract<"FlightWgpuSamplerDescriptor"> #else Handle #end;
typedef WgpuRenderPipelineDescriptor = #if hl hl.Abstract<"FlightWgpuRenderPipelineDescriptor"> #else Handle #end;
typedef WgpuSampler = #if hl hl.Abstract<"FlightWgpuSampler"> #else Handle #end;
typedef WgpuShaderModule = #if hl hl.Abstract<"FlightWgpuShaderModule"> #else Handle #end;
typedef WgpuTextureView = #if hl hl.Abstract<"FlightWgpuTextureView"> #else Handle #end;

/**
	Reusable scratch memory for native out-parameters and arrays, 8-byte aligned on every target.
	hxcpp's GC byte arrays are only 4-byte aligned, which Flight rejects for `double` and `size_t`
	data. It grows on demand and is never freed; keep one per call site that needs it.
**/
@:noCompletion
class FlightScratch
{
	#if hl
	private var data:Bytes;
	#else
	private var address:Handle;
	#end
	private var size = 0;

	public function new() {}

	/** At least `length` bytes; earlier contents are not kept. **/
	public function reserve(length:Int):Ptr
	{
		if (length < 8) length = 8;
		if (length > size)
		{
			size = length;
			#if hl
			data = Bytes.alloc(length);
			#else
			final old = FlightRaw.star(address);
			if (old != null) untyped __cpp__("free({0})", old);
			address = FlightRaw.handle(untyped __cpp__("calloc({0}, 1)", length));
			#end
		}
		return #if hl FlightRaw.bytes(data) #else address #end;
	}

	public inline function getDouble(offset:Int):Float
	{
		#if hl
		return data.getDouble(offset);
		#else
		final base = FlightRaw.star(address);
		return untyped __cpp__("*(double *)((char *)({0}) + {1})", base, offset);
		#end
	}

	public inline function setDouble(offset:Int, value:Float):Void
	{
		#if hl
		data.setDouble(offset, value);
		#else
		final base = FlightRaw.star(address);
		untyped __cpp__("*(double *)((char *)({0}) + {1}) = {2}", base, offset, value);
		#end
	}

	/** The low 32 bits at `offset`, as `getInt32` on little-endian `Bytes` reads them. **/
	public inline function getInt32(offset:Int):Int
	{
		#if hl
		return data.getInt32(offset);
		#else
		final base = FlightRaw.star(address);
		return untyped __cpp__("*(int *)((char *)({0}) + {1})", base, offset);
		#end
	}
}

/**
	Typed forwarders over flight-hx's raw externs, identical on HashLink and hxcpp. flight-hx
	generates these functions only as raw externs whose parameter types differ by target, so the
	Haxe-only lanes (stock Stage3D, the desktop scale9 remap) call them through here. C strings are
	taken as `String`. Only the functions those lanes use are listed.
**/
@:noCompletion
#if cpp
@:include("flight_ffi.h")
@:cppInclude("flight_ffi.h")
@:cppInclude("string.h")
#end
class FlightRaw
{
	#if cpp
	public static inline function star(value:Handle):cpp.Star<cpp.Void> return Handle.toStar(value);

	public static inline function handle(value:cpp.Star<cpp.Void>):Handle return Handle.fromStar(value);
	#end

	/** A Flight typed value (`flight.Path`, `flight.Matrix`, a render pass, ...) as a `Ptr`. **/
	public static inline function fromNative<T>(value:T):Ptr
		return #if hl cast value #else handle(cast value) #end;

	/** A `Ptr` as a Flight typed value. **/
	public static inline function toNative<T>(value:Ptr):T
		return #if hl cast value #else cast star(value) #end;

	public static inline function bytes(value:Bytes):Ptr
		return #if hl value.getData().bytes #else handle(untyped __cpp__("(void *)({0}->getBase())", value.getData())) #end;

	public static inline function constData(data:ConstData):Ptr
		return #if hl data #else handle(untyped __cpp__("(void *)({0})", data)) #end;

	public static inline function mutableData(data:MutableData):Ptr
		return #if hl data #else handle(untyped __cpp__("(void *)({0})", data)) #end;

	/** Copies `length` bytes the caller lends into a new `Bytes`. **/
	public static function copyData(data:ConstData, length:Int):Bytes
	{
		final copy = Bytes.alloc(length);
		#if hl
		copy.getData().bytes.blit(0, data, 0, length);
		#else
		untyped __cpp__("memcpy({0}->getBase(), {1}, {2})", copy.getData(), data, length);
		#end
		return copy;
	}


	public static inline function appendShapeGeometryCommand(arg0:Ptr, arg1:String, arg2:Ptr, arg3:Int):Void
		#if hl flight.nativeapi.NativeAppend.appendShapeGeometryCommand(flight.nativeapi.Handles.HandleRefOfPath.fromRaw(arg0), arg1, flight.nativeapi.Handles.HandleFfiVecHandleOfShapeCommandToken.fromRaw(arg2), arg3) #else untyped __cpp__("flight_append_shape_geometry_command((void *)({0}), (const char *)({1}), (void *)({2}), {3})", star(arg0), cpp.ConstCharStar.fromString(arg1), star(arg2), arg3) #end;
	public static inline function getPathCommandOperandCount(arg0:Int):Int
		return #if hl flight.nativeapi.NativeGet.getPathCommandOperandCount(arg0) #else (untyped __cpp__("flight_get_path_command_operand_count({0})", arg0) : Int) #end;
	public static inline function getPathCommands(arg0:Ptr, arg1:Ptr, arg2:Int, arg3:Ptr):Bool
		return #if hl flight.nativeapi.NativeGet.getPathCommands(flight.nativeapi.Handles.HandleRefOfPath.fromRaw(arg0), flight.nativeapi.Handles.Handleu8.fromRaw(arg1), arg2, flight.nativeapi.Handles.Handleusize.fromRaw(arg3)) #else (untyped __cpp__("flight_get_path_commands((void *)({0}), (void *)({1}), {2}, (void *)({3}))", star(arg0), star(arg1), arg2, star(arg3)) : Bool) #end;
	public static inline function getPathData(arg0:Ptr, arg1:Ptr, arg2:Int, arg3:Ptr):Bool
		return #if hl flight.nativeapi.NativeGet.getPathData(flight.nativeapi.Handles.HandleRefOfPath.fromRaw(arg0), flight.nativeapi.Handles.Handlef64.fromRaw(arg1), arg2, flight.nativeapi.Handles.Handleusize.fromRaw(arg3)) #else (untyped __cpp__("flight_get_path_data((void *)({0}), (void *)({1}), {2}, (void *)({3}))", star(arg0), star(arg1), arg2, star(arg3)) : Bool) #end;
	public static inline function getShapeCommands(arg0:flight.FlightNode):Ptr
		return #if hl flight.nativeapi.NativeGet.getShapeCommands(flight.nativeapi.Handles.HandleFlightNode.fromRaw(arg0))?.raw #else handle(untyped __cpp__("(void *)flight_get_shape_commands((const FlightNode *)({0}))", arg0)) #end;
	public static inline function vecShapeCommandTokenFree(arg0:Ptr):Void
		#if hl flight.nativeapi.NativeVec.vecShapeCommandTokenFree(flight.nativeapi.Handles.HandleFfiVecHandleOfShapeCommandToken.fromRaw(arg0)) #else untyped __cpp__("flight_vec_shape_command_token_free((void *)({0}))", star(arg0)) #end;
	public static inline function appendWgpuBindGroupBuffer(arg0:WgpuBindGroupDescriptor, arg1:Int, arg2:WgpuBuffer, arg3:haxe.Int64, arg4:haxe.Int64):Bool
		return #if hl flight.nativeapi.NativeAppend.appendWgpuBindGroupBuffer(flight.nativeapi.Handles.HandleFlightWgpuBindGroupDescriptor.fromRaw(arg0), arg1, flight.nativeapi.Handles.HandleFlightWgpuBuffer.fromRaw(arg2), arg3, arg4) #else (untyped __cpp__("flight_append_wgpu_bind_group_buffer((FlightWgpuBindGroupDescriptor *)({0}), {1}, (const FlightWgpuBuffer *)({2}), (uint64_t)({3}), (uint64_t)({4}))", star(arg0), arg1, star(arg2), arg3, arg4) : Bool) #end;
	public static inline function appendWgpuBindGroupLayoutBuffer(arg0:WgpuBindGroupLayoutDescriptor, arg1:Int, arg2:Int, arg3:Bool, arg4:Bool):Bool
		return #if hl flight.nativeapi.NativeAppend.appendWgpuBindGroupLayoutBuffer(flight.nativeapi.Handles.HandleFlightWgpuBindGroupLayoutDescriptor.fromRaw(arg0), arg1, arg2, arg3, arg4) #else (untyped __cpp__("flight_append_wgpu_bind_group_layout_buffer((FlightWgpuBindGroupLayoutDescriptor *)({0}), {1}, {2}, {3}, {4})", star(arg0), arg1, arg2, arg3, arg4) : Bool) #end;
	public static inline function appendWgpuBindGroupLayoutSampler(arg0:WgpuBindGroupLayoutDescriptor, arg1:Int, arg2:Int, arg3:Bool):Bool
		return #if hl flight.nativeapi.NativeAppend.appendWgpuBindGroupLayoutSampler(flight.nativeapi.Handles.HandleFlightWgpuBindGroupLayoutDescriptor.fromRaw(arg0), arg1, arg2, arg3) #else (untyped __cpp__("flight_append_wgpu_bind_group_layout_sampler((FlightWgpuBindGroupLayoutDescriptor *)({0}), {1}, {2}, {3})", star(arg0), arg1, arg2, arg3) : Bool) #end;
	public static inline function appendWgpuBindGroupLayoutTexture(arg0:WgpuBindGroupLayoutDescriptor, arg1:Int, arg2:Int, arg3:Int):Bool
		return #if hl flight.nativeapi.NativeAppend.appendWgpuBindGroupLayoutTexture(flight.nativeapi.Handles.HandleFlightWgpuBindGroupLayoutDescriptor.fromRaw(arg0), arg1, arg2, arg3) #else (untyped __cpp__("flight_append_wgpu_bind_group_layout_texture((FlightWgpuBindGroupLayoutDescriptor *)({0}), {1}, {2}, {3})", star(arg0), arg1, arg2, arg3) : Bool) #end;
	public static inline function appendWgpuBindGroupSampler(arg0:WgpuBindGroupDescriptor, arg1:Int, arg2:WgpuSampler):Bool
		return #if hl flight.nativeapi.NativeAppend.appendWgpuBindGroupSampler(flight.nativeapi.Handles.HandleFlightWgpuBindGroupDescriptor.fromRaw(arg0), arg1, flight.nativeapi.Handles.HandleFlightWgpuSampler.fromRaw(arg2)) #else (untyped __cpp__("flight_append_wgpu_bind_group_sampler((FlightWgpuBindGroupDescriptor *)({0}), {1}, (const FlightWgpuSampler *)({2}))", star(arg0), arg1, star(arg2)) : Bool) #end;
	public static inline function appendWgpuBindGroupTextureView(arg0:WgpuBindGroupDescriptor, arg1:Int, arg2:WgpuTextureView):Bool
		return #if hl flight.nativeapi.NativeAppend.appendWgpuBindGroupTextureView(flight.nativeapi.Handles.HandleFlightWgpuBindGroupDescriptor.fromRaw(arg0), arg1, flight.nativeapi.Handles.HandleFlightWgpuTextureView.fromRaw(arg2)) #else (untyped __cpp__("flight_append_wgpu_bind_group_texture_view((FlightWgpuBindGroupDescriptor *)({0}), {1}, (const FlightWgpuTextureView *)({2}))", star(arg0), arg1, star(arg2)) : Bool) #end;
	public static inline function appendWgpuRenderPipelineBindGroupLayout(arg0:WgpuRenderPipelineDescriptor, arg1:WgpuBindGroupLayout):Bool
		return #if hl flight.nativeapi.NativeAppend.appendWgpuRenderPipelineBindGroupLayout(flight.nativeapi.Handles.HandleFlightWgpuRenderPipelineDescriptor.fromRaw(arg0), flight.nativeapi.Handles.HandleFlightWgpuBindGroupLayout.fromRaw(arg1)) #else (untyped __cpp__("flight_append_wgpu_render_pipeline_bind_group_layout((FlightWgpuRenderPipelineDescriptor *)({0}), (const FlightWgpuBindGroupLayout *)({1}))", star(arg0), star(arg1)) : Bool) #end;
	public static inline function appendWgpuRenderPipelineVertexAttribute(arg0:WgpuRenderPipelineDescriptor, arg1:Int, arg2:haxe.Int64, arg3:Int):Bool
		return #if hl flight.nativeapi.NativeAppend.appendWgpuRenderPipelineVertexAttribute(flight.nativeapi.Handles.HandleFlightWgpuRenderPipelineDescriptor.fromRaw(arg0), arg1, arg2, arg3) #else (untyped __cpp__("flight_append_wgpu_render_pipeline_vertex_attribute((FlightWgpuRenderPipelineDescriptor *)({0}), {1}, (uint64_t)({2}), {3})", star(arg0), arg1, arg2, arg3) : Bool) #end;
	public static inline function appendWgpuRenderPipelineVertexBuffer(arg0:WgpuRenderPipelineDescriptor, arg1:haxe.Int64, arg2:Int):Bool
		return #if hl flight.nativeapi.NativeAppend.appendWgpuRenderPipelineVertexBuffer(flight.nativeapi.Handles.HandleFlightWgpuRenderPipelineDescriptor.fromRaw(arg0), arg1, arg2) #else (untyped __cpp__("flight_append_wgpu_render_pipeline_vertex_buffer((FlightWgpuRenderPipelineDescriptor *)({0}), (uint64_t)({1}), {2})", star(arg0), arg1, arg2) : Bool) #end;
	public static inline function beginWgpuCustomDraw(arg0:Ptr):WgpuCustomDrawHandle
		return #if hl flight.nativeapi.NativeBegin.beginWgpuCustomDraw(flight.nativeapi.Handles.HandleFlightWgpuRenderPassHandle.fromRaw(arg0))?.raw #else handle(untyped __cpp__("(void *)flight_begin_wgpu_custom_draw((FlightWgpuRenderPassHandle *)({0}))", star(arg0))) #end;
	public static inline function beginWgpuRenderPass(arg0:Ptr, arg1:Ptr, arg2:Ptr):Ptr
		return #if hl flight.nativeapi.NativeBegin.beginWgpuRenderPass(flight.nativeapi.Handles.HandleWgpuRenderState.fromRaw(arg0), flight.nativeapi.Handles.HandleWgpuRenderTarget.fromRaw(arg1), flight.nativeapi.Handles.HandleRenderTargetClear.fromRaw(arg2))?.raw #else handle(untyped __cpp__("(void *)flight_begin_wgpu_render_pass((void *)({0}), (void *)({1}), (void *)({2}))", star(arg0), star(arg1), star(arg2))) #end;
	public static inline function createWgpuBindGroup(arg0:Ptr, arg1:WgpuBindGroupDescriptor):WgpuBindGroup
		return #if hl flight.nativeapi.NativeCreate.createWgpuBindGroup(flight.nativeapi.Handles.HandleWgpuRenderState.fromRaw(arg0), flight.nativeapi.Handles.HandleFlightWgpuBindGroupDescriptor.fromRaw(arg1))?.raw #else handle(untyped __cpp__("(void *)flight_create_wgpu_bind_group((void *)({0}), (const FlightWgpuBindGroupDescriptor *)({1}))", star(arg0), star(arg1))) #end;
	public static inline function createWgpuBindGroupDescriptor(arg0:WgpuBindGroupLayout):WgpuBindGroupDescriptor
		return #if hl flight.nativeapi.NativeCreate.createWgpuBindGroupDescriptor(flight.nativeapi.Handles.HandleFlightWgpuBindGroupLayout.fromRaw(arg0))?.raw #else handle(untyped __cpp__("(void *)flight_create_wgpu_bind_group_descriptor((const FlightWgpuBindGroupLayout *)({0}))", star(arg0))) #end;
	public static inline function createWgpuBindGroupLayout(arg0:Ptr, arg1:WgpuBindGroupLayoutDescriptor):WgpuBindGroupLayout
		return #if hl flight.nativeapi.NativeCreate.createWgpuBindGroupLayout(flight.nativeapi.Handles.HandleWgpuRenderState.fromRaw(arg0), flight.nativeapi.Handles.HandleFlightWgpuBindGroupLayoutDescriptor.fromRaw(arg1))?.raw #else handle(untyped __cpp__("(void *)flight_create_wgpu_bind_group_layout((void *)({0}), (const FlightWgpuBindGroupLayoutDescriptor *)({1}))", star(arg0), star(arg1))) #end;
	public static inline function createWgpuBindGroupLayoutDescriptor():WgpuBindGroupLayoutDescriptor
		return #if hl flight.nativeapi.NativeCreate.createWgpuBindGroupLayoutDescriptor()?.raw #else handle(untyped __cpp__("(void *)flight_create_wgpu_bind_group_layout_descriptor()")) #end;
	public static inline function createWgpuBuffer(arg0:Ptr, arg1:haxe.Int64, arg2:Int):WgpuBuffer
		return #if hl flight.nativeapi.NativeCreate.createWgpuBuffer(flight.nativeapi.Handles.HandleWgpuRenderState.fromRaw(arg0), arg1, arg2)?.raw #else handle(untyped __cpp__("(void *)flight_create_wgpu_buffer((void *)({0}), (uint64_t)({1}), {2})", star(arg0), arg1, arg2)) #end;
	public static inline function createWgpuCustomDrawRenderPipeline(arg0:WgpuCustomDrawHandle, arg1:WgpuRenderPipelineDescriptor):WgpuRenderPipeline
		return #if hl flight.nativeapi.NativeCreate.createWgpuCustomDrawRenderPipeline(flight.nativeapi.Handles.HandleFlightWgpuCustomDrawHandle.fromRaw(arg0), flight.nativeapi.Handles.HandleFlightWgpuRenderPipelineDescriptor.fromRaw(arg1))?.raw #else handle(untyped __cpp__("(void *)flight_create_wgpu_custom_draw_render_pipeline((FlightWgpuCustomDrawHandle *)({0}), (const FlightWgpuRenderPipelineDescriptor *)({1}))", star(arg0), star(arg1))) #end;
	public static inline function createWgpuRenderPipelineDescriptor(arg0:WgpuShaderModule, arg1:String, arg2:String):WgpuRenderPipelineDescriptor
		return #if hl flight.nativeapi.NativeCreate.createWgpuRenderPipelineDescriptor(flight.nativeapi.Handles.HandleFlightWgpuShaderModule.fromRaw(arg0), arg1, arg2)?.raw #else handle(untyped __cpp__("(void *)flight_create_wgpu_render_pipeline_descriptor((const FlightWgpuShaderModule *)({0}), (const char *)({1}), (const char *)({2}))", star(arg0), cpp.ConstCharStar.fromString(arg1), cpp.ConstCharStar.fromString(arg2))) #end;
	/** A sampler filtering with `filter` (0 nearest, 1 linear) at both stages, `mipmapFilter` between mip levels, and `addressMode` (0 clamp, 1 repeat) on every axis. **/
	public static function createWgpuSampler(arg0:Ptr, filter:Int, mipmapFilter:Int, addressMode:Int):WgpuSampler
	{
		final descriptor = createWgpuSamplerDescriptor(filter, addressMode);
		if (descriptor == null) return null;
		setWgpuSamplerDescriptorFilters(descriptor, filter, filter, mipmapFilter);
		final sampler = #if hl flight.nativeapi.NativeCreate.createWgpuSampler(flight.nativeapi.Handles.HandleWgpuRenderState.fromRaw(arg0), flight.nativeapi.Handles.HandleFlightWgpuSamplerDescriptor.fromRaw(descriptor))?.raw #else handle(untyped __cpp__("(void *)flight_create_wgpu_sampler((void *)({0}), (const FlightWgpuSamplerDescriptor *)({1}))", star(arg0), star(descriptor))) #end;
		freeWgpuSamplerDescriptor(descriptor);
		return sampler;
	}
	public static inline function createWgpuSamplerDescriptor(arg0:Int, arg1:Int):WgpuSamplerDescriptor
		return #if hl flight.nativeapi.NativeCreate.createWgpuSamplerDescriptor(arg0, arg1)?.raw #else handle(untyped __cpp__("(void *)flight_create_wgpu_sampler_descriptor({0}, {1})", arg0, arg1)) #end;
	public static inline function setWgpuSamplerDescriptorFilters(arg0:WgpuSamplerDescriptor, arg1:Int, arg2:Int, arg3:Int):Bool
		return #if hl flight.nativeapi.NativeSet.setWgpuSamplerDescriptorFilters(flight.nativeapi.Handles.HandleFlightWgpuSamplerDescriptor.fromRaw(arg0), arg1, arg2, arg3) #else (untyped __cpp__("flight_set_wgpu_sampler_descriptor_filters((FlightWgpuSamplerDescriptor *)({0}), {1}, {2}, {3})", star(arg0), arg1, arg2, arg3) : Bool) #end;
	public static inline function freeWgpuSamplerDescriptor(arg0:WgpuSamplerDescriptor):Void
		#if hl flight.nativeapi.NativeFree.freeWgpuSamplerDescriptor(flight.nativeapi.Handles.HandleFlightWgpuSamplerDescriptor.fromRaw(arg0)) #else untyped __cpp__("flight_free_wgpu_sampler_descriptor((FlightWgpuSamplerDescriptor *)({0}))", star(arg0)) #end;
	public static inline function createWgpuShaderModule(arg0:Ptr, arg1:String):WgpuShaderModule
		return #if hl flight.nativeapi.NativeCreate.createWgpuShaderModule(flight.nativeapi.Handles.HandleWgpuRenderState.fromRaw(arg0), arg1)?.raw #else handle(untyped __cpp__("(void *)flight_create_wgpu_shader_module((void *)({0}), (const char *)({1}))", star(arg0), cpp.ConstCharStar.fromString(arg1))) #end;
	public static inline function createWgpuTexture(arg0:Ptr, arg1:Ptr):Ptr
		return #if hl flight.nativeapi.NativeCreate.createWgpuTexture(flight.nativeapi.Handles.HandleWgpuRenderState.fromRaw(arg0), flight.nativeapi.Handles.HandleFfiWgpuTextureDescriptor.fromRaw(arg1))?.raw #else handle(untyped __cpp__("(void *)flight_create_wgpu_texture((void *)({0}), (void *)({1}))", star(arg0), star(arg1))) #end;
	public static inline function createWgpuTextureDescriptor(arg0:Int, arg1:Int):Ptr
		return #if hl flight.nativeapi.NativeCreate.createWgpuTextureDescriptor(arg0, arg1)?.raw #else handle(untyped __cpp__("(void *)flight_create_wgpu_texture_descriptor({0}, {1})", arg0, arg1)) #end;
	public static inline function createWgpuTextureRenderTarget(arg0:Ptr, arg1:Float, arg2:Float, arg3:Int, arg4:Int, arg5:Int):Ptr
		return #if hl flight.nativeapi.NativeCreate.createWgpuTextureRenderTarget(flight.nativeapi.Handles.HandleWgpuRenderState.fromRaw(arg0), arg1, arg2, arg3, arg4, arg5)?.raw #else handle(untyped __cpp__("(void *)flight_create_wgpu_texture_render_target((void *)({0}), {1}, {2}, {3}, {4}, {5})", star(arg0), arg1, arg2, arg3, arg4, arg5)) #end;
	public static inline function createWgpuTextureView(arg0:Ptr, arg1:Ptr, arg2:Int, arg3:Int, arg4:Int, arg5:Int, arg6:Int):WgpuTextureView
		return #if hl flight.nativeapi.NativeCreate.createWgpuTextureView(flight.nativeapi.Handles.HandleWgpuRenderState.fromRaw(arg0), flight.nativeapi.Handles.HandleFfiWgpuTextureHandle.fromRaw(arg1), arg2, arg3, arg4, arg5, arg6)?.raw #else handle(untyped __cpp__("(void *)flight_create_wgpu_texture_view((void *)({0}), (void *)({1}), {2}, {3}, {4}, {5}, {6})", star(arg0), star(arg1), arg2, arg3, arg4, arg5, arg6)) #end;
	public static inline function getWgpuDeviceDownlevelFlags(arg0:Ptr):Ptr
		return #if hl flight.nativeapi.NativeGet.getWgpuDeviceDownlevelFlags(flight.nativeapi.Handles.HandleWgpuDevice.fromRaw(arg0))?.raw #else handle(untyped __cpp__("flight_get_wgpu_device_downlevel_flags((void *)({0}))", star(arg0))) #end;
	public static inline function getWgpuDeviceDownlevelFlagsVertexStorage(arg0:Ptr):Bool
		return #if hl flight.nativeapi.NativeGet.getWgpuDeviceDownlevelFlagsVertexStorage(flight.nativeapi.Handles.HandleWgpuDeviceDownlevelFlags.fromRaw(arg0)) #else (untyped __cpp__("flight_get_wgpu_device_downlevel_flags_vertex_storage((void *)({0}))", star(arg0)) : Bool) #end;
	public static inline function getWgpuDeviceLimits(arg0:Ptr):Ptr
		return #if hl flight.nativeapi.NativeGet.getWgpuDeviceLimits(flight.nativeapi.Handles.HandleWgpuDevice.fromRaw(arg0))?.raw #else handle(untyped __cpp__("flight_get_wgpu_device_limits((void *)({0}))", star(arg0))) #end;
	public static inline function getWgpuDeviceLimitsMaxInterStageShaderVariables(arg0:Ptr):Int
		return #if hl flight.nativeapi.NativeGet.getWgpuDeviceLimitsMaxInterStageShaderVariables(flight.nativeapi.Handles.HandleWgpuDeviceLimits.fromRaw(arg0)) #else (untyped __cpp__("(int)flight_get_wgpu_device_limits_max_inter_stage_shader_variables((void *)({0}))", star(arg0)) : Int) #end;
	public static inline function getWgpuDeviceLimitsMaxStorageBuffersPerShaderStage(arg0:Ptr):Int
		return #if hl flight.nativeapi.NativeGet.getWgpuDeviceLimitsMaxStorageBuffersPerShaderStage(flight.nativeapi.Handles.HandleWgpuDeviceLimits.fromRaw(arg0)) #else (untyped __cpp__("(int)flight_get_wgpu_device_limits_max_storage_buffers_per_shader_stage((void *)({0}))", star(arg0)) : Int) #end;
	public static inline function freeWgpuDeviceDownlevelFlags(arg0:Ptr):Void
		#if hl flight.nativeapi.NativeFree.freeWgpuDeviceDownlevelFlags(flight.nativeapi.Handles.HandleWgpuDeviceDownlevelFlags.fromRaw(arg0)) #else untyped __cpp__("flight_free_wgpu_device_downlevel_flags((void *)({0}))", star(arg0)) #end;
	public static inline function freeWgpuDeviceLimits(arg0:Ptr):Void
		#if hl flight.nativeapi.NativeFree.freeWgpuDeviceLimits(flight.nativeapi.Handles.HandleWgpuDeviceLimits.fromRaw(arg0)) #else untyped __cpp__("flight_free_wgpu_device_limits((void *)({0}))", star(arg0)) #end;
	public static inline function beginWgpuCustomRenderTargetDraw(arg0:Ptr, arg1:WgpuCustomRenderTarget, arg2:Ptr):WgpuCustomDrawHandle
		return #if hl flight.nativeapi.NativeBegin.beginWgpuCustomRenderTargetDraw(flight.nativeapi.Handles.HandleWgpuRenderState.fromRaw(arg0), flight.nativeapi.Handles.HandleFlightWgpuCustomRenderTarget.fromRaw(arg1), flight.nativeapi.Handles.HandleRenderTargetClear.fromRaw(arg2))?.raw #else handle(untyped __cpp__("(void *)flight_begin_wgpu_custom_render_target_draw((void *)({0}), (const FlightWgpuCustomRenderTarget *)({1}), (void *)({2}))", star(arg0), star(arg1), star(arg2))) #end;
	public static inline function createWgpuAttachmentTexture(arg0:Ptr, arg1:Int, arg2:Int, arg3:Int, arg4:Int):Ptr
		return #if hl flight.nativeapi.NativeCreate.createWgpuAttachmentTexture(flight.nativeapi.Handles.HandleWgpuRenderState.fromRaw(arg0), arg1, arg2, arg3, arg4)?.raw #else handle(untyped __cpp__("flight_create_wgpu_attachment_texture((void *)({0}), {1}, {2}, {3}, {4})", star(arg0), arg1, arg2, arg3, arg4)) #end;
	public static inline function createWgpuCustomRenderTarget(arg0:Ptr, arg1:Ptr, arg2:Ptr, arg3:Ptr):WgpuCustomRenderTarget
		return #if hl flight.nativeapi.NativeCreate.createWgpuCustomRenderTarget(flight.nativeapi.Handles.HandleWgpuRenderState.fromRaw(arg0), flight.nativeapi.Handles.HandleFfiWgpuTextureHandle.fromRaw(arg1), flight.nativeapi.Handles.HandleFfiWgpuTextureHandle.fromRaw(arg2), flight.nativeapi.Handles.HandleFfiWgpuTextureHandle.fromRaw(arg3))?.raw #else handle(untyped __cpp__("(void *)flight_create_wgpu_custom_render_target((void *)({0}), (void *)({1}), (void *)({2}), (void *)({3}))", star(arg0), star(arg1), star(arg2), star(arg3))) #end;
	public static inline function endWgpuCustomRenderTargetDraw(arg0:Ptr, arg1:WgpuCustomDrawHandle):Bool
		return #if hl flight.nativeapi.NativeEnd.endWgpuCustomRenderTargetDraw(flight.nativeapi.Handles.HandleWgpuRenderState.fromRaw(arg0), flight.nativeapi.Handles.HandleFlightWgpuCustomDrawHandle.fromRaw(arg1)) #else (untyped __cpp__("flight_end_wgpu_custom_render_target_draw((void *)({0}), (FlightWgpuCustomDrawHandle *)({1}))", star(arg0), star(arg1)) : Bool) #end;
	public static inline function freeWgpuCustomRenderTarget(arg0:WgpuCustomRenderTarget):Void
		#if hl flight.nativeapi.NativeFree.freeWgpuCustomRenderTarget(flight.nativeapi.Handles.HandleFlightWgpuCustomRenderTarget.fromRaw(arg0)) #else untyped __cpp__("flight_free_wgpu_custom_render_target((FlightWgpuCustomRenderTarget *)({0}))", star(arg0)) #end;
	public static inline function readWgpuTexture(arg0:Ptr, arg1:Ptr, arg2:Int, arg3:Int, arg4:Int, arg5:Int, arg6:Int, arg7:Int, arg8:Int, arg9:Ptr, arg10:Int):Bool
		return #if hl flight.nativeapi.NativeRead.readWgpuTexture(flight.nativeapi.Handles.HandleWgpuRenderState.fromRaw(arg0), flight.nativeapi.Handles.HandleFfiWgpuTextureHandle.fromRaw(arg1), arg2, arg3, arg4, arg5, arg6, arg7, arg8, flight.nativeapi.Handles.Handleu8.fromRaw(arg9), arg10) #else (untyped __cpp__("flight_read_wgpu_texture((void *)({0}), (void *)({1}), {2}, {3}, {4}, {5}, {6}, {7}, {8}, (void *)({9}), {10})", star(arg0), star(arg1), arg2, arg3, arg4, arg5, arg6, arg7, arg8, star(arg9), arg10) : Bool) #end;
	public static inline function setWgpuCustomDrawStencilReference(arg0:WgpuCustomDrawHandle, arg1:Int):Bool
		return #if hl flight.nativeapi.NativeSet.setWgpuCustomDrawStencilReference(flight.nativeapi.Handles.HandleFlightWgpuCustomDrawHandle.fromRaw(arg0), arg1) #else (untyped __cpp__("flight_set_wgpu_custom_draw_stencil_reference((FlightWgpuCustomDrawHandle *)({0}), {1})", star(arg0), arg1) : Bool) #end;
	public static inline function setWgpuRenderPipelineBlendComponents(arg0:WgpuRenderPipelineDescriptor, arg1:Int, arg2:Int, arg3:Int, arg4:Int, arg5:Int, arg6:Int):Bool
		return #if hl flight.nativeapi.NativeSet.setWgpuRenderPipelineBlendComponents(flight.nativeapi.Handles.HandleFlightWgpuRenderPipelineDescriptor.fromRaw(arg0), arg1, arg2, arg3, arg4, arg5, arg6) #else (untyped __cpp__("flight_set_wgpu_render_pipeline_blend_components((FlightWgpuRenderPipelineDescriptor *)({0}), {1}, {2}, {3}, {4}, {5}, {6})", star(arg0), arg1, arg2, arg3, arg4, arg5, arg6) : Bool) #end;
	public static inline function setWgpuRenderPipelineColorWriteMask(arg0:WgpuRenderPipelineDescriptor, arg1:Int):Bool
		return #if hl flight.nativeapi.NativeSet.setWgpuRenderPipelineColorWriteMask(flight.nativeapi.Handles.HandleFlightWgpuRenderPipelineDescriptor.fromRaw(arg0), arg1) #else (untyped __cpp__("flight_set_wgpu_render_pipeline_color_write_mask((FlightWgpuRenderPipelineDescriptor *)({0}), {1})", star(arg0), arg1) : Bool) #end;
	public static inline function setWgpuRenderPipelineStencilFace(arg0:WgpuRenderPipelineDescriptor, arg1:Int, arg2:Int, arg3:Int, arg4:Int, arg5:Int):Bool
		return #if hl flight.nativeapi.NativeSet.setWgpuRenderPipelineStencilFace(flight.nativeapi.Handles.HandleFlightWgpuRenderPipelineDescriptor.fromRaw(arg0), arg1, arg2, arg3, arg4, arg5) #else (untyped __cpp__("flight_set_wgpu_render_pipeline_stencil_face((FlightWgpuRenderPipelineDescriptor *)({0}), {1}, {2}, {3}, {4}, {5})", star(arg0), arg1, arg2, arg3, arg4, arg5) : Bool) #end;
	public static inline function setWgpuRenderPipelineStencilMasks(arg0:WgpuRenderPipelineDescriptor, arg1:Int, arg2:Int):Bool
		return #if hl flight.nativeapi.NativeSet.setWgpuRenderPipelineStencilMasks(flight.nativeapi.Handles.HandleFlightWgpuRenderPipelineDescriptor.fromRaw(arg0), arg1, arg2) #else (untyped __cpp__("flight_set_wgpu_render_pipeline_stencil_masks((FlightWgpuRenderPipelineDescriptor *)({0}), {1}, {2})", star(arg0), arg1, arg2) : Bool) #end;
	public static inline function destroyWgpuTextureRenderTargetRef(arg0:Ptr):Void
		#if hl flight.nativeapi.NativeDestroy.destroyWgpuTextureRenderTargetRef(flight.nativeapi.Handles.HandleRefOfWgpuTextureRenderTarget.fromRaw(arg0)) #else untyped __cpp__("flight_destroy_wgpu_texture_render_target_ref((void *)({0}))", star(arg0)) #end;
	public static inline function drawWgpuCustom(arg0:WgpuCustomDrawHandle, arg1:Int, arg2:Int, arg3:Int, arg4:Int):Bool
		return #if hl flight.nativeapi.NativeDraw.drawWgpuCustom(flight.nativeapi.Handles.HandleFlightWgpuCustomDrawHandle.fromRaw(arg0), arg1, arg2, arg3, arg4) #else (untyped __cpp__("flight_draw_wgpu_custom((FlightWgpuCustomDrawHandle *)({0}), {1}, {2}, {3}, {4})", star(arg0), arg1, arg2, arg3, arg4) : Bool) #end;
	public static inline function drawWgpuCustomIndexed(arg0:WgpuCustomDrawHandle, arg1:Int, arg2:Int, arg3:Int, arg4:Int, arg5:Int):Bool
		return #if hl flight.nativeapi.NativeDraw.drawWgpuCustomIndexed(flight.nativeapi.Handles.HandleFlightWgpuCustomDrawHandle.fromRaw(arg0), arg1, arg2, arg3, arg4, arg5) #else (untyped __cpp__("flight_draw_wgpu_custom_indexed((FlightWgpuCustomDrawHandle *)({0}), {1}, {2}, {3}, {4}, {5})", star(arg0), arg1, arg2, arg3, arg4, arg5) : Bool) #end;
	public static inline function endWgpuCustomDraw(arg0:WgpuCustomDrawHandle):Bool
		return #if hl flight.nativeapi.NativeEnd.endWgpuCustomDraw(flight.nativeapi.Handles.HandleFlightWgpuCustomDrawHandle.fromRaw(arg0)) #else (untyped __cpp__("flight_end_wgpu_custom_draw((FlightWgpuCustomDrawHandle *)({0}))", star(arg0)) : Bool) #end;
	public static inline function endWgpuRenderPass(arg0:Ptr):Bool
		return #if hl flight.nativeapi.NativeEnd.endWgpuRenderPass(flight.nativeapi.Handles.HandleFlightWgpuRenderPassHandle.fromRaw(arg0)) #else (untyped __cpp__("flight_end_wgpu_render_pass((FlightWgpuRenderPassHandle *)({0}))", star(arg0)) : Bool) #end;
	public static inline function freeWgpuBindGroup(arg0:WgpuBindGroup):Void
		#if hl flight.nativeapi.NativeFree.freeWgpuBindGroup(flight.nativeapi.Handles.HandleFlightWgpuBindGroup.fromRaw(arg0)) #else untyped __cpp__("flight_free_wgpu_bind_group((FlightWgpuBindGroup *)({0}))", star(arg0)) #end;
	public static inline function freeWgpuBindGroupDescriptor(arg0:WgpuBindGroupDescriptor):Void
		#if hl flight.nativeapi.NativeFree.freeWgpuBindGroupDescriptor(flight.nativeapi.Handles.HandleFlightWgpuBindGroupDescriptor.fromRaw(arg0)) #else untyped __cpp__("flight_free_wgpu_bind_group_descriptor((FlightWgpuBindGroupDescriptor *)({0}))", star(arg0)) #end;
	public static inline function freeWgpuBindGroupLayout(arg0:WgpuBindGroupLayout):Void
		#if hl flight.nativeapi.NativeFree.freeWgpuBindGroupLayout(flight.nativeapi.Handles.HandleFlightWgpuBindGroupLayout.fromRaw(arg0)) #else untyped __cpp__("flight_free_wgpu_bind_group_layout((FlightWgpuBindGroupLayout *)({0}))", star(arg0)) #end;
	public static inline function freeWgpuBindGroupLayoutDescriptor(arg0:WgpuBindGroupLayoutDescriptor):Void
		#if hl flight.nativeapi.NativeFree.freeWgpuBindGroupLayoutDescriptor(flight.nativeapi.Handles.HandleFlightWgpuBindGroupLayoutDescriptor.fromRaw(arg0)) #else untyped __cpp__("flight_free_wgpu_bind_group_layout_descriptor((FlightWgpuBindGroupLayoutDescriptor *)({0}))", star(arg0)) #end;
	public static inline function freeWgpuBuffer(arg0:WgpuBuffer):Void
		#if hl flight.nativeapi.NativeFree.freeWgpuBuffer(flight.nativeapi.Handles.HandleFlightWgpuBuffer.fromRaw(arg0)) #else untyped __cpp__("flight_free_wgpu_buffer((FlightWgpuBuffer *)({0}))", star(arg0)) #end;
	public static inline function freeWgpuCustomDraw(arg0:WgpuCustomDrawHandle):Void
		#if hl flight.nativeapi.NativeFree.freeWgpuCustomDraw(flight.nativeapi.Handles.HandleFlightWgpuCustomDrawHandle.fromRaw(arg0)) #else untyped __cpp__("flight_free_wgpu_custom_draw((FlightWgpuCustomDrawHandle *)({0}))", star(arg0)) #end;
	public static inline function freeWgpuRenderPassHandle(arg0:Ptr):Void
		#if hl flight.nativeapi.NativeFree.freeWgpuRenderPassHandle(flight.nativeapi.Handles.HandleFlightWgpuRenderPassHandle.fromRaw(arg0)) #else untyped __cpp__("flight_free_wgpu_render_pass_handle((FlightWgpuRenderPassHandle *)({0}))", star(arg0)) #end;
	public static inline function freeWgpuRenderPipeline(arg0:WgpuRenderPipeline):Void
		#if hl flight.nativeapi.NativeFree.freeWgpuRenderPipeline(flight.nativeapi.Handles.HandleFlightWgpuRenderPipeline.fromRaw(arg0)) #else untyped __cpp__("flight_free_wgpu_render_pipeline((FlightWgpuRenderPipeline *)({0}))", star(arg0)) #end;
	public static inline function freeWgpuRenderPipelineDescriptor(arg0:WgpuRenderPipelineDescriptor):Void
		#if hl flight.nativeapi.NativeFree.freeWgpuRenderPipelineDescriptor(flight.nativeapi.Handles.HandleFlightWgpuRenderPipelineDescriptor.fromRaw(arg0)) #else untyped __cpp__("flight_free_wgpu_render_pipeline_descriptor((FlightWgpuRenderPipelineDescriptor *)({0}))", star(arg0)) #end;
	public static inline function freeWgpuSampler(arg0:WgpuSampler):Void
		#if hl flight.nativeapi.NativeFree.freeWgpuSampler(flight.nativeapi.Handles.HandleFlightWgpuSampler.fromRaw(arg0)) #else untyped __cpp__("flight_free_wgpu_sampler((FlightWgpuSampler *)({0}))", star(arg0)) #end;
	public static inline function freeWgpuShaderModule(arg0:WgpuShaderModule):Void
		#if hl flight.nativeapi.NativeFree.freeWgpuShaderModule(flight.nativeapi.Handles.HandleFlightWgpuShaderModule.fromRaw(arg0)) #else untyped __cpp__("flight_free_wgpu_shader_module((FlightWgpuShaderModule *)({0}))", star(arg0)) #end;
	public static inline function freeWgpuTextureDescriptor(arg0:Ptr):Void
		#if hl flight.nativeapi.NativeFree.freeWgpuTextureDescriptor(flight.nativeapi.Handles.HandleFfiWgpuTextureDescriptor.fromRaw(arg0)) #else untyped __cpp__("flight_free_wgpu_texture_descriptor((void *)({0}))", star(arg0)) #end;
	public static inline function freeWgpuTextureHandle(arg0:Ptr):Void
		#if hl flight.nativeapi.NativeFree.freeWgpuTextureHandle(flight.nativeapi.Handles.HandleFfiWgpuTextureHandle.fromRaw(arg0)) #else untyped __cpp__("flight_free_wgpu_texture_handle((void *)({0}))", star(arg0)) #end;
	public static inline function freeWgpuTextureRenderTargetRef(arg0:Ptr):Void
		#if hl flight.nativeapi.NativeFree.freeWgpuTextureRenderTargetRef(flight.nativeapi.Handles.HandleRefOfWgpuTextureRenderTarget.fromRaw(arg0)) #else untyped __cpp__("flight_free_wgpu_texture_render_target_ref((void *)({0}))", star(arg0)) #end;
	public static inline function freeWgpuTextureView(arg0:WgpuTextureView):Void
		#if hl flight.nativeapi.NativeFree.freeWgpuTextureView(flight.nativeapi.Handles.HandleFlightWgpuTextureView.fromRaw(arg0)) #else untyped __cpp__("flight_free_wgpu_texture_view((FlightWgpuTextureView *)({0}))", star(arg0)) #end;
	public static inline function generateWgpuTextureMipmaps(arg0:Ptr, arg1:Ptr):Bool
		return #if hl flight.nativeapi.NativeGenerate.generateWgpuTextureMipmaps(flight.nativeapi.Handles.HandleWgpuRenderState.fromRaw(arg0), flight.nativeapi.Handles.HandleFfiWgpuTextureHandle.fromRaw(arg1)) #else (untyped __cpp__("flight_generate_wgpu_texture_mipmaps((void *)({0}), (void *)({1}))", star(arg0), star(arg1)) : Bool) #end;
	public static inline function setWgpuCustomDrawBindGroup(arg0:WgpuCustomDrawHandle, arg1:Int, arg2:WgpuBindGroup, arg3:Ptr, arg4:Int):Bool
		return #if hl flight.nativeapi.NativeSet.setWgpuCustomDrawBindGroup(flight.nativeapi.Handles.HandleFlightWgpuCustomDrawHandle.fromRaw(arg0), arg1, flight.nativeapi.Handles.HandleFlightWgpuBindGroup.fromRaw(arg2), flight.nativeapi.Handles.HandleUint32TConst.fromRaw(arg3), arg4) #else (untyped __cpp__("flight_set_wgpu_custom_draw_bind_group((FlightWgpuCustomDrawHandle *)({0}), {1}, (const FlightWgpuBindGroup *)({2}), (void *)({3}), {4})", star(arg0), arg1, star(arg2), star(arg3), arg4) : Bool) #end;
	public static inline function setWgpuCustomDrawIndexBuffer(arg0:WgpuCustomDrawHandle, arg1:WgpuBuffer, arg2:Int, arg3:haxe.Int64):Bool
		return #if hl flight.nativeapi.NativeSet.setWgpuCustomDrawIndexBuffer(flight.nativeapi.Handles.HandleFlightWgpuCustomDrawHandle.fromRaw(arg0), flight.nativeapi.Handles.HandleFlightWgpuBuffer.fromRaw(arg1), arg2, arg3) #else (untyped __cpp__("flight_set_wgpu_custom_draw_index_buffer((FlightWgpuCustomDrawHandle *)({0}), (const FlightWgpuBuffer *)({1}), {2}, (uint64_t)({3}))", star(arg0), star(arg1), arg2, arg3) : Bool) #end;
	public static inline function setWgpuCustomDrawPipeline(arg0:WgpuCustomDrawHandle, arg1:WgpuRenderPipeline):Bool
		return #if hl flight.nativeapi.NativeSet.setWgpuCustomDrawPipeline(flight.nativeapi.Handles.HandleFlightWgpuCustomDrawHandle.fromRaw(arg0), flight.nativeapi.Handles.HandleFlightWgpuRenderPipeline.fromRaw(arg1)) #else (untyped __cpp__("flight_set_wgpu_custom_draw_pipeline((FlightWgpuCustomDrawHandle *)({0}), (const FlightWgpuRenderPipeline *)({1}))", star(arg0), star(arg1)) : Bool) #end;
	public static inline function setWgpuCustomDrawScissorRect(arg0:WgpuCustomDrawHandle, arg1:Int, arg2:Int, arg3:Int, arg4:Int):Bool
		return #if hl flight.nativeapi.NativeSet.setWgpuCustomDrawScissorRect(flight.nativeapi.Handles.HandleFlightWgpuCustomDrawHandle.fromRaw(arg0), arg1, arg2, arg3, arg4) #else (untyped __cpp__("flight_set_wgpu_custom_draw_scissor_rect((FlightWgpuCustomDrawHandle *)({0}), {1}, {2}, {3}, {4})", star(arg0), arg1, arg2, arg3, arg4) : Bool) #end;
	public static inline function setWgpuCustomDrawVertexBuffer(arg0:WgpuCustomDrawHandle, arg1:Int, arg2:WgpuBuffer, arg3:haxe.Int64):Bool
		return #if hl flight.nativeapi.NativeSet.setWgpuCustomDrawVertexBuffer(flight.nativeapi.Handles.HandleFlightWgpuCustomDrawHandle.fromRaw(arg0), arg1, flight.nativeapi.Handles.HandleFlightWgpuBuffer.fromRaw(arg2), arg3) #else (untyped __cpp__("flight_set_wgpu_custom_draw_vertex_buffer((FlightWgpuCustomDrawHandle *)({0}), {1}, (const FlightWgpuBuffer *)({2}), (uint64_t)({3}))", star(arg0), arg1, star(arg2), arg3) : Bool) #end;
	public static inline function setWgpuRenderPipelineBlend(arg0:WgpuRenderPipelineDescriptor, arg1:Int):Bool
		return #if hl flight.nativeapi.NativeSet.setWgpuRenderPipelineBlend(flight.nativeapi.Handles.HandleFlightWgpuRenderPipelineDescriptor.fromRaw(arg0), arg1) #else (untyped __cpp__("flight_set_wgpu_render_pipeline_blend((FlightWgpuRenderPipelineDescriptor *)({0}), {1})", star(arg0), arg1) : Bool) #end;
	public static inline function setWgpuRenderPipelineDepth(arg0:WgpuRenderPipelineDescriptor, arg1:Bool, arg2:Int):Bool
		return #if hl flight.nativeapi.NativeSet.setWgpuRenderPipelineDepth(flight.nativeapi.Handles.HandleFlightWgpuRenderPipelineDescriptor.fromRaw(arg0), arg1, arg2) #else (untyped __cpp__("flight_set_wgpu_render_pipeline_depth((FlightWgpuRenderPipelineDescriptor *)({0}), {1}, {2})", star(arg0), arg1, arg2) : Bool) #end;
	public static inline function setWgpuRenderPipelinePrimitive(arg0:WgpuRenderPipelineDescriptor, arg1:Int, arg2:Int, arg3:Int):Bool
		return #if hl flight.nativeapi.NativeSet.setWgpuRenderPipelinePrimitive(flight.nativeapi.Handles.HandleFlightWgpuRenderPipelineDescriptor.fromRaw(arg0), arg1, arg2, arg3) #else (untyped __cpp__("flight_set_wgpu_render_pipeline_primitive((FlightWgpuRenderPipelineDescriptor *)({0}), {1}, {2}, {3})", star(arg0), arg1, arg2, arg3) : Bool) #end;
	public static inline function setWgpuTextureDescriptorDepthOrArrayLayers(arg0:Ptr, arg1:Int):Bool
		return #if hl flight.nativeapi.NativeSet.setWgpuTextureDescriptorDepthOrArrayLayers(flight.nativeapi.Handles.HandleFfiWgpuTextureDescriptor.fromRaw(arg0), arg1) #else (untyped __cpp__("flight_set_wgpu_texture_descriptor_depth_or_array_layers((void *)({0}), {1})", star(arg0), arg1) : Bool) #end;
	public static inline function setWgpuTextureDescriptorDimension(arg0:Ptr, arg1:Int):Bool
		return #if hl flight.nativeapi.NativeSet.setWgpuTextureDescriptorDimension(flight.nativeapi.Handles.HandleFfiWgpuTextureDescriptor.fromRaw(arg0), arg1) #else (untyped __cpp__("flight_set_wgpu_texture_descriptor_dimension((void *)({0}), {1})", star(arg0), arg1) : Bool) #end;
	public static inline function setWgpuTextureDescriptorFormat(arg0:Ptr, arg1:Int):Bool
		return #if hl flight.nativeapi.NativeSet.setWgpuTextureDescriptorFormat(flight.nativeapi.Handles.HandleFfiWgpuTextureDescriptor.fromRaw(arg0), arg1) #else (untyped __cpp__("flight_set_wgpu_texture_descriptor_format((void *)({0}), {1})", star(arg0), arg1) : Bool) #end;
	public static inline function setWgpuTextureDescriptorMipLevelCount(arg0:Ptr, arg1:Int):Bool
		return #if hl flight.nativeapi.NativeSet.setWgpuTextureDescriptorMipLevelCount(flight.nativeapi.Handles.HandleFfiWgpuTextureDescriptor.fromRaw(arg0), arg1) #else (untyped __cpp__("flight_set_wgpu_texture_descriptor_mip_level_count((void *)({0}), {1})", star(arg0), arg1) : Bool) #end;
	public static inline function wgpuTextureRenderTargetIntoRef(arg0:Ptr):Ptr
		return #if hl flight.nativeapi.NativeWgpu.wgpuTextureRenderTargetIntoRef(flight.nativeapi.Handles.HandleWgpuTextureRenderTarget.fromRaw(arg0))?.raw #else handle(untyped __cpp__("(void *)flight_wgpu_texture_render_target_into_ref((void *)({0}))", star(arg0))) #end;
	public static inline function writeWgpuBuffer(arg0:Ptr, arg1:WgpuBuffer, arg2:haxe.Int64, arg3:Ptr, arg4:Int):Bool
		return #if hl flight.nativeapi.NativeWrite.writeWgpuBuffer(flight.nativeapi.Handles.HandleWgpuRenderState.fromRaw(arg0), flight.nativeapi.Handles.HandleFlightWgpuBuffer.fromRaw(arg1), arg2, flight.nativeapi.Handles.HandleUint8TConst.fromRaw(arg3), arg4) #else (untyped __cpp__("flight_write_wgpu_buffer((void *)({0}), (const FlightWgpuBuffer *)({1}), (uint64_t)({2}), (void *)({3}), {4})", star(arg0), star(arg1), arg2, star(arg3), arg4) : Bool) #end;
	public static inline function writeWgpuTexture(arg0:Ptr, arg1:Ptr, arg2:Int, arg3:Int, arg4:Int, arg5:Int, arg6:Int, arg7:Int, arg8:Int, arg9:Ptr, arg10:Int, arg11:Int, arg12:Int):Bool
		return #if hl flight.nativeapi.NativeWrite.writeWgpuTexture(flight.nativeapi.Handles.HandleWgpuRenderState.fromRaw(arg0), flight.nativeapi.Handles.HandleFfiWgpuTextureHandle.fromRaw(arg1), arg2, arg3, arg4, arg5, arg6, arg7, arg8, flight.nativeapi.Handles.HandleUint8TConst.fromRaw(arg9), arg10, arg11, arg12) #else (untyped __cpp__("flight_write_wgpu_texture((void *)({0}), (void *)({1}), {2}, {3}, {4}, {5}, {6}, {7}, {8}, (void *)({9}), {10}, {11}, {12})", star(arg0), star(arg1), arg2, arg3, arg4, arg5, arg6, arg7, arg8, star(arg9), arg10, arg11, arg12) : Bool) #end;
}
#end
