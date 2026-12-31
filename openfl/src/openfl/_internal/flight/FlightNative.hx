package openfl._internal.flight;

#if (hl || cpp)
/**
	The Flight C functions openfl calls directly, declared exactly as flight-hx declares them in its nativeapi bindings. Declaring
	only these keeps the generated binding modules (16 MB) out of every compile. Each declaration is held to
	flight_ffi.h and to flight-hx's own declaration at the pin by scripts/check-flight-native-externs.mjs.
**/
@:noCompletion
#if cpp @:include("flight_ffi.h") @:unreflective #end
extern class FlightNative
{
	#if hl
	@:hlNative("flight", "flight_append_shape_geometry_command")
	public static function appendShapeGeometryCommand(a0:hl.Bytes, a1:hl.Bytes, a2:hl.Bytes, a3:Int):Void;
	@:hlNative("flight", "flight_append_wgpu_bind_group_buffer")
	public static function appendWgpuBindGroupBuffer(a0:hl.Abstract<"FlightWgpuBindGroupDescriptor">, a1:Int, a2:hl.Abstract<"FlightWgpuBuffer">, a3:haxe.Int64, a4:haxe.Int64):Bool;
	@:hlNative("flight", "flight_append_wgpu_bind_group_layout_buffer")
	public static function appendWgpuBindGroupLayoutBuffer(a0:hl.Abstract<"FlightWgpuBindGroupLayoutDescriptor">, a1:Int, a2:Int, a3:Bool, a4:Bool):Bool;
	@:hlNative("flight", "flight_append_wgpu_bind_group_layout_sampler")
	public static function appendWgpuBindGroupLayoutSampler(a0:hl.Abstract<"FlightWgpuBindGroupLayoutDescriptor">, a1:Int, a2:Int, a3:Bool):Bool;
	@:hlNative("flight", "flight_append_wgpu_bind_group_layout_texture")
	public static function appendWgpuBindGroupLayoutTexture(a0:hl.Abstract<"FlightWgpuBindGroupLayoutDescriptor">, a1:Int, a2:Int, a3:Int):Bool;
	@:hlNative("flight", "flight_append_wgpu_bind_group_sampler")
	public static function appendWgpuBindGroupSampler(a0:hl.Abstract<"FlightWgpuBindGroupDescriptor">, a1:Int, a2:hl.Abstract<"FlightWgpuSampler">):Bool;
	@:hlNative("flight", "flight_append_wgpu_bind_group_texture_view")
	public static function appendWgpuBindGroupTextureView(a0:hl.Abstract<"FlightWgpuBindGroupDescriptor">, a1:Int, a2:hl.Abstract<"FlightWgpuTextureView">):Bool;
	@:hlNative("flight", "flight_append_wgpu_render_pipeline_bind_group_layout")
	public static function appendWgpuRenderPipelineBindGroupLayout(a0:hl.Abstract<"FlightWgpuRenderPipelineDescriptor">, a1:hl.Abstract<"FlightWgpuBindGroupLayout">):Bool;
	@:hlNative("flight", "flight_append_wgpu_render_pipeline_vertex_attribute")
	public static function appendWgpuRenderPipelineVertexAttribute(a0:hl.Abstract<"FlightWgpuRenderPipelineDescriptor">, a1:Int, a2:haxe.Int64, a3:Int):Bool;
	@:hlNative("flight", "flight_append_wgpu_render_pipeline_vertex_buffer")
	public static function appendWgpuRenderPipelineVertexBuffer(a0:hl.Abstract<"FlightWgpuRenderPipelineDescriptor">, a1:haxe.Int64, a2:Int):Bool;
	@:hlNative("flight", "flight_begin_wgpu_custom_draw")
	public static function beginWgpuCustomDraw(a0:hl.Bytes):hl.Abstract<"FlightWgpuCustomDrawHandle">;
	@:hlNative("flight", "flight_begin_wgpu_custom_render_target_draw")
	public static function beginWgpuCustomRenderTargetDraw(a0:hl.Bytes, a1:hl.Abstract<"FlightWgpuCustomRenderTarget">, a2:hl.Bytes):hl.Abstract<"FlightWgpuCustomDrawHandle">;
	@:hlNative("flight", "flight_begin_wgpu_render_pass")
	public static function beginWgpuRenderPass(a0:hl.Bytes, a1:hl.Bytes, a2:hl.Bytes):hl.Bytes;
	@:hlNative("flight", "flight_create_json_value")
	public static function createJsonValue(a0:hl.Bytes):hl.Bytes;
	@:hlNative("flight", "flight_create_wgpu_attachment_texture")
	public static function createWgpuAttachmentTexture(a0:hl.Bytes, a1:Int, a2:Int, a3:Int, a4:Int):hl.Bytes;
	@:hlNative("flight", "flight_create_wgpu_bind_group")
	public static function createWgpuBindGroup(a0:hl.Bytes, a1:hl.Abstract<"FlightWgpuBindGroupDescriptor">):hl.Abstract<"FlightWgpuBindGroup">;
	@:hlNative("flight", "flight_create_wgpu_bind_group_descriptor")
	public static function createWgpuBindGroupDescriptor(a0:hl.Abstract<"FlightWgpuBindGroupLayout">):hl.Abstract<"FlightWgpuBindGroupDescriptor">;
	@:hlNative("flight", "flight_create_wgpu_bind_group_layout")
	public static function createWgpuBindGroupLayout(a0:hl.Bytes, a1:hl.Abstract<"FlightWgpuBindGroupLayoutDescriptor">):hl.Abstract<"FlightWgpuBindGroupLayout">;
	@:hlNative("flight", "flight_create_wgpu_bind_group_layout_descriptor")
	public static function createWgpuBindGroupLayoutDescriptor():hl.Abstract<"FlightWgpuBindGroupLayoutDescriptor">;
	@:hlNative("flight", "flight_create_wgpu_buffer")
	public static function createWgpuBuffer(a0:hl.Bytes, a1:haxe.Int64, a2:Int):hl.Abstract<"FlightWgpuBuffer">;
	@:hlNative("flight", "flight_create_wgpu_custom_draw_render_pipeline")
	public static function createWgpuCustomDrawRenderPipeline(a0:hl.Abstract<"FlightWgpuCustomDrawHandle">, a1:hl.Abstract<"FlightWgpuRenderPipelineDescriptor">):hl.Abstract<"FlightWgpuRenderPipeline">;
	@:hlNative("flight", "flight_create_wgpu_custom_render_target")
	public static function createWgpuCustomRenderTarget(a0:hl.Bytes, a1:hl.Bytes, a2:hl.Bytes, a3:hl.Bytes):hl.Abstract<"FlightWgpuCustomRenderTarget">;
	@:hlNative("flight", "flight_create_wgpu_render_pipeline_descriptor")
	public static function createWgpuRenderPipelineDescriptor(a0:hl.Abstract<"FlightWgpuShaderModule">, a1:hl.Bytes, a2:hl.Bytes):hl.Abstract<"FlightWgpuRenderPipelineDescriptor">;
	@:hlNative("flight", "flight_create_wgpu_sampler")
	public static function createWgpuSampler(a0:hl.Bytes, a1:hl.Abstract<"FlightWgpuSamplerDescriptor">):hl.Abstract<"FlightWgpuSampler">;
	@:hlNative("flight", "flight_create_wgpu_sampler_descriptor")
	public static function createWgpuSamplerDescriptor(a0:Int, a1:Int):hl.Abstract<"FlightWgpuSamplerDescriptor">;
	@:hlNative("flight", "flight_create_wgpu_shader_module")
	public static function createWgpuShaderModule(a0:hl.Bytes, a1:hl.Bytes):hl.Abstract<"FlightWgpuShaderModule">;
	@:hlNative("flight", "flight_create_wgpu_texture")
	public static function createWgpuTexture(a0:hl.Bytes, a1:hl.Bytes):hl.Bytes;
	@:hlNative("flight", "flight_create_wgpu_texture_descriptor")
	public static function createWgpuTextureDescriptor(a0:Int, a1:Int):hl.Bytes;
	@:hlNative("flight", "flight_create_wgpu_texture_render_target")
	public static function createWgpuTextureRenderTarget(a0:hl.Bytes, a1:Float, a2:Float, a3:Int, a4:Int, a5:Int):hl.Bytes;
	@:hlNative("flight", "flight_create_wgpu_texture_view")
	public static function createWgpuTextureView(a0:hl.Bytes, a1:hl.Bytes, a2:Int, a3:Int, a4:Int, a5:Int, a6:Int):hl.Abstract<"FlightWgpuTextureView">;
	@:hlNative("flight", "flight_destroy_wgpu_texture_render_target_ref")
	public static function destroyWgpuTextureRenderTargetRef(a0:hl.Bytes):Void;
	@:hlNative("flight", "flight_draw_wgpu_custom")
	public static function drawWgpuCustom(a0:hl.Abstract<"FlightWgpuCustomDrawHandle">, a1:Int, a2:Int, a3:Int, a4:Int):Bool;
	@:hlNative("flight", "flight_draw_wgpu_custom_indexed")
	public static function drawWgpuCustomIndexed(a0:hl.Abstract<"FlightWgpuCustomDrawHandle">, a1:Int, a2:Int, a3:Int, a4:Int, a5:Int):Bool;
	@:hlNative("flight", "flight_end_wgpu_custom_draw")
	public static function endWgpuCustomDraw(a0:hl.Abstract<"FlightWgpuCustomDrawHandle">):Bool;
	@:hlNative("flight", "flight_end_wgpu_custom_render_target_draw")
	public static function endWgpuCustomRenderTargetDraw(a0:hl.Bytes, a1:hl.Abstract<"FlightWgpuCustomDrawHandle">):Bool;
	@:hlNative("flight", "flight_end_wgpu_render_pass")
	public static function endWgpuRenderPass(a0:hl.Bytes):Bool;
	@:hlNative("flight", "flight_free_json_value")
	public static function freeJsonValue(a0:hl.Bytes):Void;
	@:hlNative("flight", "flight_free_wgpu_bind_group")
	public static function freeWgpuBindGroup(a0:hl.Abstract<"FlightWgpuBindGroup">):Void;
	@:hlNative("flight", "flight_free_wgpu_bind_group_descriptor")
	public static function freeWgpuBindGroupDescriptor(a0:hl.Abstract<"FlightWgpuBindGroupDescriptor">):Void;
	@:hlNative("flight", "flight_free_wgpu_bind_group_layout")
	public static function freeWgpuBindGroupLayout(a0:hl.Abstract<"FlightWgpuBindGroupLayout">):Void;
	@:hlNative("flight", "flight_free_wgpu_bind_group_layout_descriptor")
	public static function freeWgpuBindGroupLayoutDescriptor(a0:hl.Abstract<"FlightWgpuBindGroupLayoutDescriptor">):Void;
	@:hlNative("flight", "flight_free_wgpu_buffer")
	public static function freeWgpuBuffer(a0:hl.Abstract<"FlightWgpuBuffer">):Void;
	@:hlNative("flight", "flight_free_wgpu_custom_draw")
	public static function freeWgpuCustomDraw(a0:hl.Abstract<"FlightWgpuCustomDrawHandle">):Void;
	@:hlNative("flight", "flight_free_wgpu_custom_render_target")
	public static function freeWgpuCustomRenderTarget(a0:hl.Abstract<"FlightWgpuCustomRenderTarget">):Void;
	@:hlNative("flight", "flight_free_wgpu_device_downlevel_flags")
	public static function freeWgpuDeviceDownlevelFlags(a0:hl.Bytes):Void;
	@:hlNative("flight", "flight_free_wgpu_device_limits")
	public static function freeWgpuDeviceLimits(a0:hl.Bytes):Void;
	@:hlNative("flight", "flight_free_wgpu_render_pass_handle")
	public static function freeWgpuRenderPassHandle(a0:hl.Bytes):Void;
	@:hlNative("flight", "flight_free_wgpu_render_pipeline")
	public static function freeWgpuRenderPipeline(a0:hl.Abstract<"FlightWgpuRenderPipeline">):Void;
	@:hlNative("flight", "flight_free_wgpu_render_pipeline_descriptor")
	public static function freeWgpuRenderPipelineDescriptor(a0:hl.Abstract<"FlightWgpuRenderPipelineDescriptor">):Void;
	@:hlNative("flight", "flight_free_wgpu_sampler")
	public static function freeWgpuSampler(a0:hl.Abstract<"FlightWgpuSampler">):Void;
	@:hlNative("flight", "flight_free_wgpu_sampler_descriptor")
	public static function freeWgpuSamplerDescriptor(a0:hl.Abstract<"FlightWgpuSamplerDescriptor">):Void;
	@:hlNative("flight", "flight_free_wgpu_shader_module")
	public static function freeWgpuShaderModule(a0:hl.Abstract<"FlightWgpuShaderModule">):Void;
	@:hlNative("flight", "flight_free_wgpu_texture_descriptor")
	public static function freeWgpuTextureDescriptor(a0:hl.Bytes):Void;
	@:hlNative("flight", "flight_free_wgpu_texture_handle")
	public static function freeWgpuTextureHandle(a0:hl.Bytes):Void;
	@:hlNative("flight", "flight_free_wgpu_texture_render_target_ref")
	public static function freeWgpuTextureRenderTargetRef(a0:hl.Bytes):Void;
	@:hlNative("flight", "flight_free_wgpu_texture_view")
	public static function freeWgpuTextureView(a0:hl.Abstract<"FlightWgpuTextureView">):Void;
	@:hlNative("flight", "flight_generate_wgpu_texture_mipmaps")
	public static function generateWgpuTextureMipmaps(a0:hl.Bytes, a1:hl.Bytes):Bool;
	@:hlNative("flight", "flight_get_json_value_text")
	public static function getJsonValueText(a0:hl.Bytes):hl.Bytes;
	@:hlNative("flight", "flight_get_path_command_operand_count")
	public static function getPathCommandOperandCount(a0:Int):Int;
	@:hlNative("flight", "flight_get_path_commands")
	public static function getPathCommands(a0:hl.Bytes, a1:hl.Bytes, a2:Int, a3:hl.Bytes):Bool;
	@:hlNative("flight", "flight_get_path_data")
	public static function getPathData(a0:hl.Bytes, a1:hl.Bytes, a2:Int, a3:hl.Bytes):Bool;
	@:hlNative("flight", "flight_get_shape_commands")
	public static function getShapeCommands(a0:flight._hl.FlightNode):hl.Bytes;
	@:hlNative("flight", "flight_get_storage_json")
	public static function getStorageJson(a0:hl.Bytes, a1:hl.Bytes, a2:hl.Bytes, a3:hl.Bytes):Int;
	@:hlNative("flight", "flight_get_wgpu_device_downlevel_flags")
	public static function getWgpuDeviceDownlevelFlags(a0:hl.Bytes):hl.Bytes;
	@:hlNative("flight", "flight_get_wgpu_device_downlevel_flags_vertex_storage")
	public static function getWgpuDeviceDownlevelFlagsVertexStorage(a0:hl.Bytes):Bool;
	@:hlNative("flight", "flight_get_wgpu_device_limits")
	public static function getWgpuDeviceLimits(a0:hl.Bytes):hl.Bytes;
	@:hlNative("flight", "flight_get_wgpu_device_limits_max_inter_stage_shader_variables")
	public static function getWgpuDeviceLimitsMaxInterStageShaderVariables(a0:hl.Bytes):Int;
	@:hlNative("flight", "flight_get_wgpu_device_limits_max_storage_buffers_per_shader_stage")
	public static function getWgpuDeviceLimitsMaxStorageBuffersPerShaderStage(a0:hl.Bytes):Int;
	@:hlNative("flight", "flight_read_wgpu_texture")
	public static function readWgpuTexture(a0:hl.Bytes, a1:hl.Bytes, a2:Int, a3:Int, a4:Int, a5:Int, a6:Int, a7:Int, a8:Int, a9:hl.Bytes, a10:Int):Bool;
	@:hlNative("flight", "flight_set_custom_shader_effect_uniform_numbers")
	public static function setCustomShaderEffectUniformNumbers(a0:hl.Bytes, a1:hl.Bytes, a2:hl.Bytes, a3:Int):Void;
	@:hlNative("flight", "flight_set_storage_json")
	public static function setStorageJson(a0:hl.Bytes, a1:hl.Bytes, a2:hl.Bytes, a3:hl.Bytes, a4:hl.Bytes):Int;
	@:hlNative("flight", "flight_set_wgpu_custom_draw_bind_group")
	public static function setWgpuCustomDrawBindGroup(a0:hl.Abstract<"FlightWgpuCustomDrawHandle">, a1:Int, a2:hl.Abstract<"FlightWgpuBindGroup">, a3:hl.Bytes, a4:Int):Bool;
	@:hlNative("flight", "flight_set_wgpu_custom_draw_index_buffer")
	public static function setWgpuCustomDrawIndexBuffer(a0:hl.Abstract<"FlightWgpuCustomDrawHandle">, a1:hl.Abstract<"FlightWgpuBuffer">, a2:Int, a3:haxe.Int64):Bool;
	@:hlNative("flight", "flight_set_wgpu_custom_draw_pipeline")
	public static function setWgpuCustomDrawPipeline(a0:hl.Abstract<"FlightWgpuCustomDrawHandle">, a1:hl.Abstract<"FlightWgpuRenderPipeline">):Bool;
	@:hlNative("flight", "flight_set_wgpu_custom_draw_scissor_rect")
	public static function setWgpuCustomDrawScissorRect(a0:hl.Abstract<"FlightWgpuCustomDrawHandle">, a1:Int, a2:Int, a3:Int, a4:Int):Bool;
	@:hlNative("flight", "flight_set_wgpu_custom_draw_stencil_reference")
	public static function setWgpuCustomDrawStencilReference(a0:hl.Abstract<"FlightWgpuCustomDrawHandle">, a1:Int):Bool;
	@:hlNative("flight", "flight_set_wgpu_custom_draw_vertex_buffer")
	public static function setWgpuCustomDrawVertexBuffer(a0:hl.Abstract<"FlightWgpuCustomDrawHandle">, a1:Int, a2:hl.Abstract<"FlightWgpuBuffer">, a3:haxe.Int64):Bool;
	@:hlNative("flight", "flight_set_wgpu_render_pipeline_blend")
	public static function setWgpuRenderPipelineBlend(a0:hl.Abstract<"FlightWgpuRenderPipelineDescriptor">, a1:Int):Bool;
	@:hlNative("flight", "flight_set_wgpu_render_pipeline_blend_components")
	public static function setWgpuRenderPipelineBlendComponents(a0:hl.Abstract<"FlightWgpuRenderPipelineDescriptor">, a1:Int, a2:Int, a3:Int, a4:Int, a5:Int, a6:Int):Bool;
	@:hlNative("flight", "flight_set_wgpu_render_pipeline_color_write_mask")
	public static function setWgpuRenderPipelineColorWriteMask(a0:hl.Abstract<"FlightWgpuRenderPipelineDescriptor">, a1:Int):Bool;
	@:hlNative("flight", "flight_set_wgpu_render_pipeline_depth")
	public static function setWgpuRenderPipelineDepth(a0:hl.Abstract<"FlightWgpuRenderPipelineDescriptor">, a1:Bool, a2:Int):Bool;
	@:hlNative("flight", "flight_set_wgpu_render_pipeline_primitive")
	public static function setWgpuRenderPipelinePrimitive(a0:hl.Abstract<"FlightWgpuRenderPipelineDescriptor">, a1:Int, a2:Int, a3:Int):Bool;
	@:hlNative("flight", "flight_set_wgpu_render_pipeline_stencil_face")
	public static function setWgpuRenderPipelineStencilFace(a0:hl.Abstract<"FlightWgpuRenderPipelineDescriptor">, a1:Int, a2:Int, a3:Int, a4:Int, a5:Int):Bool;
	@:hlNative("flight", "flight_set_wgpu_render_pipeline_stencil_masks")
	public static function setWgpuRenderPipelineStencilMasks(a0:hl.Abstract<"FlightWgpuRenderPipelineDescriptor">, a1:Int, a2:Int):Bool;
	@:hlNative("flight", "flight_set_wgpu_sampler_descriptor_filters")
	public static function setWgpuSamplerDescriptorFilters(a0:hl.Abstract<"FlightWgpuSamplerDescriptor">, a1:Int, a2:Int, a3:Int):Bool;
	@:hlNative("flight", "flight_set_wgpu_texture_descriptor_depth_or_array_layers")
	public static function setWgpuTextureDescriptorDepthOrArrayLayers(a0:hl.Bytes, a1:Int):Bool;
	@:hlNative("flight", "flight_set_wgpu_texture_descriptor_dimension")
	public static function setWgpuTextureDescriptorDimension(a0:hl.Bytes, a1:Int):Bool;
	@:hlNative("flight", "flight_set_wgpu_texture_descriptor_format")
	public static function setWgpuTextureDescriptorFormat(a0:hl.Bytes, a1:Int):Bool;
	@:hlNative("flight", "flight_set_wgpu_texture_descriptor_mip_level_count")
	public static function setWgpuTextureDescriptorMipLevelCount(a0:hl.Bytes, a1:Int):Bool;
	@:hlNative("flight", "flight_vec_shape_command_token_free")
	public static function vecShapeCommandTokenFree(a0:hl.Bytes):Void;
	@:hlNative("flight", "flight_wgpu_texture_render_target_into_ref")
	public static function wgpuTextureRenderTargetIntoRef(a0:hl.Bytes):hl.Bytes;
	@:hlNative("flight", "flight_write_wgpu_buffer")
	public static function writeWgpuBuffer(a0:hl.Bytes, a1:hl.Abstract<"FlightWgpuBuffer">, a2:haxe.Int64, a3:hl.Bytes, a4:Int):Bool;
	@:hlNative("flight", "flight_write_wgpu_texture")
	public static function writeWgpuTexture(a0:hl.Bytes, a1:hl.Bytes, a2:Int, a3:Int, a4:Int, a5:Int, a6:Int, a7:Int, a8:Int, a9:hl.Bytes, a10:Int, a11:Int, a12:Int):Bool;
	#else
	@:native("flight_append_shape_geometry_command")
	public static function appendShapeGeometryCommand(a0:cpp.Star<cpp.Void>, a1:cpp.ConstCharStar, a2:cpp.Star<cpp.Void>, a3:Int):Void;
	@:native("flight_append_wgpu_bind_group_buffer")
	public static function appendWgpuBindGroupBuffer(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuBindGroupDescriptor>, a1:Int, a2:cpp.ConstStar<flight._cpp.raw.types.FlightWgpuBuffer>, a3:haxe.Int64, a4:haxe.Int64):Bool;
	@:native("flight_append_wgpu_bind_group_layout_buffer")
	public static function appendWgpuBindGroupLayoutBuffer(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuBindGroupLayoutDescriptor>, a1:Int, a2:Int, a3:Bool, a4:Bool):Bool;
	@:native("flight_append_wgpu_bind_group_layout_sampler")
	public static function appendWgpuBindGroupLayoutSampler(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuBindGroupLayoutDescriptor>, a1:Int, a2:Int, a3:Bool):Bool;
	@:native("flight_append_wgpu_bind_group_layout_texture")
	public static function appendWgpuBindGroupLayoutTexture(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuBindGroupLayoutDescriptor>, a1:Int, a2:Int, a3:Int):Bool;
	@:native("flight_append_wgpu_bind_group_sampler")
	public static function appendWgpuBindGroupSampler(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuBindGroupDescriptor>, a1:Int, a2:cpp.ConstStar<flight._cpp.raw.types.FlightWgpuSampler>):Bool;
	@:native("flight_append_wgpu_bind_group_texture_view")
	public static function appendWgpuBindGroupTextureView(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuBindGroupDescriptor>, a1:Int, a2:cpp.ConstStar<flight._cpp.raw.types.FlightWgpuTextureView>):Bool;
	@:native("flight_append_wgpu_render_pipeline_bind_group_layout")
	public static function appendWgpuRenderPipelineBindGroupLayout(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuRenderPipelineDescriptor>, a1:cpp.ConstStar<flight._cpp.raw.types.FlightWgpuBindGroupLayout>):Bool;
	@:native("flight_append_wgpu_render_pipeline_vertex_attribute")
	public static function appendWgpuRenderPipelineVertexAttribute(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuRenderPipelineDescriptor>, a1:Int, a2:haxe.Int64, a3:Int):Bool;
	@:native("flight_append_wgpu_render_pipeline_vertex_buffer")
	public static function appendWgpuRenderPipelineVertexBuffer(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuRenderPipelineDescriptor>, a1:haxe.Int64, a2:Int):Bool;
	@:native("flight_begin_wgpu_custom_draw")
	public static function beginWgpuCustomDraw(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuRenderPassHandle>):cpp.Star<flight._cpp.raw.types.FlightWgpuCustomDrawHandle>;
	@:native("flight_begin_wgpu_custom_render_target_draw")
	public static function beginWgpuCustomRenderTargetDraw(a0:cpp.Star<cpp.Void>, a1:cpp.ConstStar<flight._cpp.raw.types.FlightWgpuCustomRenderTarget>, a2:cpp.Star<cpp.Void>):cpp.Star<flight._cpp.raw.types.FlightWgpuCustomDrawHandle>;
	@:native("flight_begin_wgpu_render_pass")
	public static function beginWgpuRenderPass(a0:cpp.Star<cpp.Void>, a1:cpp.Star<cpp.Void>, a2:cpp.Star<cpp.Void>):cpp.Star<flight._cpp.raw.types.FlightWgpuRenderPassHandle>;
	@:native("flight_create_json_value")
	public static function createJsonValue(a0:cpp.ConstCharStar):cpp.Star<cpp.Void>;
	@:native("flight_create_wgpu_attachment_texture")
	public static function createWgpuAttachmentTexture(a0:cpp.Star<cpp.Void>, a1:Int, a2:Int, a3:Int, a4:Int):cpp.Star<cpp.Void>;
	@:native("flight_create_wgpu_bind_group")
	public static function createWgpuBindGroup(a0:cpp.Star<cpp.Void>, a1:cpp.ConstStar<flight._cpp.raw.types.FlightWgpuBindGroupDescriptor>):cpp.Star<flight._cpp.raw.types.FlightWgpuBindGroup>;
	@:native("flight_create_wgpu_bind_group_descriptor")
	public static function createWgpuBindGroupDescriptor(a0:cpp.ConstStar<flight._cpp.raw.types.FlightWgpuBindGroupLayout>):cpp.Star<flight._cpp.raw.types.FlightWgpuBindGroupDescriptor>;
	@:native("flight_create_wgpu_bind_group_layout")
	public static function createWgpuBindGroupLayout(a0:cpp.Star<cpp.Void>, a1:cpp.ConstStar<flight._cpp.raw.types.FlightWgpuBindGroupLayoutDescriptor>):cpp.Star<flight._cpp.raw.types.FlightWgpuBindGroupLayout>;
	@:native("flight_create_wgpu_bind_group_layout_descriptor")
	public static function createWgpuBindGroupLayoutDescriptor():cpp.Star<flight._cpp.raw.types.FlightWgpuBindGroupLayoutDescriptor>;
	@:native("flight_create_wgpu_buffer")
	public static function createWgpuBuffer(a0:cpp.Star<cpp.Void>, a1:haxe.Int64, a2:Int):cpp.Star<flight._cpp.raw.types.FlightWgpuBuffer>;
	@:native("flight_create_wgpu_custom_draw_render_pipeline")
	public static function createWgpuCustomDrawRenderPipeline(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuCustomDrawHandle>, a1:cpp.ConstStar<flight._cpp.raw.types.FlightWgpuRenderPipelineDescriptor>):cpp.Star<flight._cpp.raw.types.FlightWgpuRenderPipeline>;
	@:native("flight_create_wgpu_custom_render_target")
	public static function createWgpuCustomRenderTarget(a0:cpp.Star<cpp.Void>, a1:cpp.Star<cpp.Void>, a2:cpp.Star<cpp.Void>, a3:cpp.Star<cpp.Void>):cpp.Star<flight._cpp.raw.types.FlightWgpuCustomRenderTarget>;
	@:native("flight_create_wgpu_render_pipeline_descriptor")
	public static function createWgpuRenderPipelineDescriptor(a0:cpp.ConstStar<flight._cpp.raw.types.FlightWgpuShaderModule>, a1:cpp.ConstCharStar, a2:cpp.ConstCharStar):cpp.Star<flight._cpp.raw.types.FlightWgpuRenderPipelineDescriptor>;
	@:native("flight_create_wgpu_sampler")
	public static function createWgpuSampler(a0:cpp.Star<cpp.Void>, a1:cpp.ConstStar<flight._cpp.raw.types.FlightWgpuSamplerDescriptor>):cpp.Star<flight._cpp.raw.types.FlightWgpuSampler>;
	@:native("flight_create_wgpu_sampler_descriptor")
	public static function createWgpuSamplerDescriptor(a0:Int, a1:Int):cpp.Star<flight._cpp.raw.types.FlightWgpuSamplerDescriptor>;
	@:native("flight_create_wgpu_shader_module")
	public static function createWgpuShaderModule(a0:cpp.Star<cpp.Void>, a1:cpp.ConstCharStar):cpp.Star<flight._cpp.raw.types.FlightWgpuShaderModule>;
	@:native("flight_create_wgpu_texture")
	public static function createWgpuTexture(a0:cpp.Star<cpp.Void>, a1:cpp.Star<cpp.Void>):cpp.Star<cpp.Void>;
	@:native("flight_create_wgpu_texture_descriptor")
	public static function createWgpuTextureDescriptor(a0:Int, a1:Int):cpp.Star<cpp.Void>;
	@:native("flight_create_wgpu_texture_render_target")
	public static function createWgpuTextureRenderTarget(a0:cpp.Star<cpp.Void>, a1:Float, a2:Float, a3:Int, a4:Int, a5:Int):cpp.Star<cpp.Void>;
	@:native("flight_create_wgpu_texture_view")
	public static function createWgpuTextureView(a0:cpp.Star<cpp.Void>, a1:cpp.Star<cpp.Void>, a2:Int, a3:Int, a4:Int, a5:Int, a6:Int):cpp.Star<flight._cpp.raw.types.FlightWgpuTextureView>;
	@:native("flight_destroy_wgpu_texture_render_target_ref")
	public static function destroyWgpuTextureRenderTargetRef(a0:cpp.Star<cpp.Void>):Void;
	@:native("flight_draw_wgpu_custom")
	public static function drawWgpuCustom(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuCustomDrawHandle>, a1:Int, a2:Int, a3:Int, a4:Int):Bool;
	@:native("flight_draw_wgpu_custom_indexed")
	public static function drawWgpuCustomIndexed(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuCustomDrawHandle>, a1:Int, a2:Int, a3:Int, a4:Int, a5:Int):Bool;
	@:native("flight_end_wgpu_custom_draw")
	public static function endWgpuCustomDraw(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuCustomDrawHandle>):Bool;
	@:native("flight_end_wgpu_custom_render_target_draw")
	public static function endWgpuCustomRenderTargetDraw(a0:cpp.Star<cpp.Void>, a1:cpp.Star<flight._cpp.raw.types.FlightWgpuCustomDrawHandle>):Bool;
	@:native("flight_end_wgpu_render_pass")
	public static function endWgpuRenderPass(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuRenderPassHandle>):Bool;
	@:native("flight_free_json_value")
	public static function freeJsonValue(a0:cpp.Star<cpp.Void>):Void;
	@:native("flight_free_wgpu_bind_group")
	public static function freeWgpuBindGroup(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuBindGroup>):Void;
	@:native("flight_free_wgpu_bind_group_descriptor")
	public static function freeWgpuBindGroupDescriptor(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuBindGroupDescriptor>):Void;
	@:native("flight_free_wgpu_bind_group_layout")
	public static function freeWgpuBindGroupLayout(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuBindGroupLayout>):Void;
	@:native("flight_free_wgpu_bind_group_layout_descriptor")
	public static function freeWgpuBindGroupLayoutDescriptor(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuBindGroupLayoutDescriptor>):Void;
	@:native("flight_free_wgpu_buffer")
	public static function freeWgpuBuffer(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuBuffer>):Void;
	@:native("flight_free_wgpu_custom_draw")
	public static function freeWgpuCustomDraw(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuCustomDrawHandle>):Void;
	@:native("flight_free_wgpu_custom_render_target")
	public static function freeWgpuCustomRenderTarget(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuCustomRenderTarget>):Void;
	@:native("flight_free_wgpu_device_downlevel_flags")
	public static function freeWgpuDeviceDownlevelFlags(a0:cpp.Star<cpp.Void>):Void;
	@:native("flight_free_wgpu_device_limits")
	public static function freeWgpuDeviceLimits(a0:cpp.Star<cpp.Void>):Void;
	@:native("flight_free_wgpu_render_pass_handle")
	public static function freeWgpuRenderPassHandle(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuRenderPassHandle>):Void;
	@:native("flight_free_wgpu_render_pipeline")
	public static function freeWgpuRenderPipeline(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuRenderPipeline>):Void;
	@:native("flight_free_wgpu_render_pipeline_descriptor")
	public static function freeWgpuRenderPipelineDescriptor(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuRenderPipelineDescriptor>):Void;
	@:native("flight_free_wgpu_sampler")
	public static function freeWgpuSampler(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuSampler>):Void;
	@:native("flight_free_wgpu_sampler_descriptor")
	public static function freeWgpuSamplerDescriptor(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuSamplerDescriptor>):Void;
	@:native("flight_free_wgpu_shader_module")
	public static function freeWgpuShaderModule(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuShaderModule>):Void;
	@:native("flight_free_wgpu_texture_descriptor")
	public static function freeWgpuTextureDescriptor(a0:cpp.Star<cpp.Void>):Void;
	@:native("flight_free_wgpu_texture_handle")
	public static function freeWgpuTextureHandle(a0:cpp.Star<cpp.Void>):Void;
	@:native("flight_free_wgpu_texture_render_target_ref")
	public static function freeWgpuTextureRenderTargetRef(a0:cpp.Star<cpp.Void>):Void;
	@:native("flight_free_wgpu_texture_view")
	public static function freeWgpuTextureView(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuTextureView>):Void;
	@:native("flight_generate_wgpu_texture_mipmaps")
	public static function generateWgpuTextureMipmaps(a0:cpp.Star<cpp.Void>, a1:cpp.Star<cpp.Void>):Bool;
	@:native("flight_get_json_value_text")
	public static function getJsonValueText(a0:cpp.Star<cpp.Void>):cpp.RawPointer<cpp.Char>;
	@:native("flight_get_path_command_operand_count")
	public static function getPathCommandOperandCount(a0:Int):Int;
	@:native("flight_get_path_commands")
	public static function getPathCommands(a0:cpp.Star<cpp.Void>, a1:cpp.Star<cpp.Void>, a2:Int, a3:cpp.Star<cpp.Void>):Bool;
	@:native("flight_get_path_data")
	public static function getPathData(a0:cpp.Star<cpp.Void>, a1:cpp.Star<cpp.Void>, a2:Int, a3:cpp.Star<cpp.Void>):Bool;
	@:native("flight_get_shape_commands")
	public static function getShapeCommands(a0:flight._cpp.FlightNode):cpp.Star<cpp.Void>;
	@:native("flight_get_storage_json")
	public static function getStorageJson(a0:cpp.Star<cpp.Void>, a1:cpp.ConstCharStar, a2:cpp.RawPointer<cpp.RawPointer<cpp.Void>>, a3:cpp.Star<cpp.Void>):Int;
	@:native("flight_get_wgpu_device_downlevel_flags")
	public static function getWgpuDeviceDownlevelFlags(a0:cpp.Star<cpp.Void>):cpp.Star<cpp.Void>;
	@:native("flight_get_wgpu_device_downlevel_flags_vertex_storage")
	public static function getWgpuDeviceDownlevelFlagsVertexStorage(a0:cpp.Star<cpp.Void>):Bool;
	@:native("flight_get_wgpu_device_limits")
	public static function getWgpuDeviceLimits(a0:cpp.Star<cpp.Void>):cpp.Star<cpp.Void>;
	@:native("flight_get_wgpu_device_limits_max_inter_stage_shader_variables")
	public static function getWgpuDeviceLimitsMaxInterStageShaderVariables(a0:cpp.Star<cpp.Void>):Int;
	@:native("flight_get_wgpu_device_limits_max_storage_buffers_per_shader_stage")
	public static function getWgpuDeviceLimitsMaxStorageBuffersPerShaderStage(a0:cpp.Star<cpp.Void>):Int;
	@:native("flight_read_wgpu_texture")
	public static function readWgpuTexture(a0:cpp.Star<cpp.Void>, a1:cpp.Star<cpp.Void>, a2:Int, a3:Int, a4:Int, a5:Int, a6:Int, a7:Int, a8:Int, a9:cpp.Star<cpp.Void>, a10:Int):Bool;
	@:native("flight_set_custom_shader_effect_uniform_numbers")
	public static function setCustomShaderEffectUniformNumbers(a0:cpp.Star<cpp.Void>, a1:cpp.ConstCharStar, a2:cpp.RawConstPointer<cpp.Float32>, a3:Int):Void;
	@:native("flight_set_storage_json")
	public static function setStorageJson(a0:cpp.Star<cpp.Void>, a1:cpp.ConstCharStar, a2:cpp.Star<cpp.Void>, a3:cpp.Star<cpp.Void>, a4:cpp.Star<cpp.Void>):Int;
	@:native("flight_set_wgpu_custom_draw_bind_group")
	public static function setWgpuCustomDrawBindGroup(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuCustomDrawHandle>, a1:Int, a2:cpp.ConstStar<flight._cpp.raw.types.FlightWgpuBindGroup>, a3:cpp.RawConstPointer<cpp.UInt32>, a4:Int):Bool;
	@:native("flight_set_wgpu_custom_draw_index_buffer")
	public static function setWgpuCustomDrawIndexBuffer(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuCustomDrawHandle>, a1:cpp.ConstStar<flight._cpp.raw.types.FlightWgpuBuffer>, a2:Int, a3:haxe.Int64):Bool;
	@:native("flight_set_wgpu_custom_draw_pipeline")
	public static function setWgpuCustomDrawPipeline(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuCustomDrawHandle>, a1:cpp.ConstStar<flight._cpp.raw.types.FlightWgpuRenderPipeline>):Bool;
	@:native("flight_set_wgpu_custom_draw_scissor_rect")
	public static function setWgpuCustomDrawScissorRect(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuCustomDrawHandle>, a1:Int, a2:Int, a3:Int, a4:Int):Bool;
	@:native("flight_set_wgpu_custom_draw_stencil_reference")
	public static function setWgpuCustomDrawStencilReference(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuCustomDrawHandle>, a1:Int):Bool;
	@:native("flight_set_wgpu_custom_draw_vertex_buffer")
	public static function setWgpuCustomDrawVertexBuffer(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuCustomDrawHandle>, a1:Int, a2:cpp.ConstStar<flight._cpp.raw.types.FlightWgpuBuffer>, a3:haxe.Int64):Bool;
	@:native("flight_set_wgpu_render_pipeline_blend")
	public static function setWgpuRenderPipelineBlend(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuRenderPipelineDescriptor>, a1:Int):Bool;
	@:native("flight_set_wgpu_render_pipeline_blend_components")
	public static function setWgpuRenderPipelineBlendComponents(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuRenderPipelineDescriptor>, a1:Int, a2:Int, a3:Int, a4:Int, a5:Int, a6:Int):Bool;
	@:native("flight_set_wgpu_render_pipeline_color_write_mask")
	public static function setWgpuRenderPipelineColorWriteMask(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuRenderPipelineDescriptor>, a1:Int):Bool;
	@:native("flight_set_wgpu_render_pipeline_depth")
	public static function setWgpuRenderPipelineDepth(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuRenderPipelineDescriptor>, a1:Bool, a2:Int):Bool;
	@:native("flight_set_wgpu_render_pipeline_primitive")
	public static function setWgpuRenderPipelinePrimitive(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuRenderPipelineDescriptor>, a1:Int, a2:Int, a3:Int):Bool;
	@:native("flight_set_wgpu_render_pipeline_stencil_face")
	public static function setWgpuRenderPipelineStencilFace(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuRenderPipelineDescriptor>, a1:Int, a2:Int, a3:Int, a4:Int, a5:Int):Bool;
	@:native("flight_set_wgpu_render_pipeline_stencil_masks")
	public static function setWgpuRenderPipelineStencilMasks(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuRenderPipelineDescriptor>, a1:Int, a2:Int):Bool;
	@:native("flight_set_wgpu_sampler_descriptor_filters")
	public static function setWgpuSamplerDescriptorFilters(a0:cpp.Star<flight._cpp.raw.types.FlightWgpuSamplerDescriptor>, a1:Int, a2:Int, a3:Int):Bool;
	@:native("flight_set_wgpu_texture_descriptor_depth_or_array_layers")
	public static function setWgpuTextureDescriptorDepthOrArrayLayers(a0:cpp.Star<cpp.Void>, a1:Int):Bool;
	@:native("flight_set_wgpu_texture_descriptor_dimension")
	public static function setWgpuTextureDescriptorDimension(a0:cpp.Star<cpp.Void>, a1:Int):Bool;
	@:native("flight_set_wgpu_texture_descriptor_format")
	public static function setWgpuTextureDescriptorFormat(a0:cpp.Star<cpp.Void>, a1:Int):Bool;
	@:native("flight_set_wgpu_texture_descriptor_mip_level_count")
	public static function setWgpuTextureDescriptorMipLevelCount(a0:cpp.Star<cpp.Void>, a1:Int):Bool;
	@:native("flight_vec_shape_command_token_free")
	public static function vecShapeCommandTokenFree(a0:cpp.Star<cpp.Void>):Void;
	@:native("flight_wgpu_texture_render_target_into_ref")
	public static function wgpuTextureRenderTargetIntoRef(a0:cpp.Star<cpp.Void>):cpp.Star<cpp.Void>;
	@:native("flight_write_wgpu_buffer")
	public static function writeWgpuBuffer(a0:cpp.Star<cpp.Void>, a1:cpp.ConstStar<flight._cpp.raw.types.FlightWgpuBuffer>, a2:haxe.Int64, a3:cpp.RawConstPointer<cpp.UInt8>, a4:Int):Bool;
	@:native("flight_write_wgpu_texture")
	public static function writeWgpuTexture(a0:cpp.Star<cpp.Void>, a1:cpp.Star<cpp.Void>, a2:Int, a3:Int, a4:Int, a5:Int, a6:Int, a7:Int, a8:Int, a9:cpp.RawConstPointer<cpp.UInt8>, a10:Int, a11:Int, a12:Int):Bool;
	#end
}
#end
