package lime.graphics.opengl.ext;

#if (openfl_flight_native_host && (hl || cpp))
import lime.graphics.OpenGLRenderContext;

/** Constructs the Lime objects for the extensions reported by a native GL driver. **/
@:noCompletion
class NativeGLExtensions
{
	public static function create(name:String, context:OpenGLRenderContext):Dynamic
	{
		return switch (name)
		{
			case "AMD_compressed_3DC_texture": @:privateAccess new AMD_compressed_3DC_texture();
			case "AMD_compressed_ATC_texture": @:privateAccess new AMD_compressed_ATC_texture();
			case "AMD_performance_monitor": @:privateAccess new AMD_performance_monitor();
			case "AMD_program_binary_Z400": @:privateAccess new AMD_program_binary_Z400();
			case "ANGLE_framebuffer_blit": @:privateAccess new ANGLE_framebuffer_blit();
			case "ANGLE_framebuffer_multisample": @:privateAccess new ANGLE_framebuffer_multisample();
			case "ANGLE_instanced_arrays": @:privateAccess new ANGLE_instanced_arrays(context);
			case "ANGLE_pack_reverse_row_order": @:privateAccess new ANGLE_pack_reverse_row_order();
			case "ANGLE_texture_compression_dxt3": @:privateAccess new ANGLE_texture_compression_dxt3();
			case "ANGLE_texture_compression_dxt5": @:privateAccess new ANGLE_texture_compression_dxt5();
			case "ANGLE_texture_usage": @:privateAccess new ANGLE_texture_usage();
			case "ANGLE_translated_shader_source": @:privateAccess new ANGLE_translated_shader_source();
			case "APPLE_copy_texture_levels": @:privateAccess new APPLE_copy_texture_levels();
			case "APPLE_framebuffer_multisample": @:privateAccess new APPLE_framebuffer_multisample();
			case "APPLE_rgb_422": @:privateAccess new APPLE_rgb_422();
			case "APPLE_sync": @:privateAccess new APPLE_sync();
			case "APPLE_texture_format_BGRA8888": @:privateAccess new APPLE_texture_format_BGRA8888();
			case "APPLE_texture_max_level": @:privateAccess new APPLE_texture_max_level();
			case "ARM_mali_program_binary": @:privateAccess new ARM_mali_program_binary();
			case "ARM_mali_shader_binary": @:privateAccess new ARM_mali_shader_binary();
			case "ARM_rgba8": @:privateAccess new ARM_rgba8();
			case "DMP_shader_binary": @:privateAccess new DMP_shader_binary();
			case "EXT_bgra": @:privateAccess new EXT_bgra();
			case "EXT_blend_minmax": @:privateAccess new EXT_blend_minmax();
			case "EXT_color_buffer_float": @:privateAccess new EXT_color_buffer_float();
			case "EXT_color_buffer_half_float": @:privateAccess new EXT_color_buffer_half_float();
			case "EXT_debug_label": @:privateAccess new EXT_debug_label();
			case "EXT_debug_marker": @:privateAccess new EXT_debug_marker();
			case "EXT_discard_framebuffer": @:privateAccess new EXT_discard_framebuffer();
			case "EXT_map_buffer_range": @:privateAccess new EXT_map_buffer_range();
			case "EXT_multi_draw_arrays": @:privateAccess new EXT_multi_draw_arrays();
			case "EXT_multisampled_render_to_texture": @:privateAccess new EXT_multisampled_render_to_texture();
			case "EXT_multiview_draw_buffers": @:privateAccess new EXT_multiview_draw_buffers();
			case "EXT_occlusion_query_boolean": @:privateAccess new EXT_occlusion_query_boolean();
			case "EXT_packed_depth_stencil": @:privateAccess new EXT_packed_depth_stencil();
			case "EXT_read_format_bgra": @:privateAccess new EXT_read_format_bgra();
			case "EXT_robustness": @:privateAccess new EXT_robustness();
			case "EXT_sRGB": @:privateAccess new EXT_sRGB();
			case "EXT_separate_shader_objects": @:privateAccess new EXT_separate_shader_objects();
			case "EXT_shader_framebuffer_fetch": @:privateAccess new EXT_shader_framebuffer_fetch();
			case "EXT_shader_texture_lod": @:privateAccess new EXT_shader_texture_lod();
			case "EXT_shadow_samplers": @:privateAccess new EXT_shadow_samplers();
			case "EXT_texture_compression_dxt1": @:privateAccess new EXT_texture_compression_dxt1();
			case "EXT_texture_compression_s3tc": @:privateAccess new EXT_texture_compression_s3tc();
			case "EXT_texture_filter_anisotropic": @:privateAccess new EXT_texture_filter_anisotropic();
			case "EXT_texture_format_BGRA8888": @:privateAccess new EXT_texture_format_BGRA8888();
			case "EXT_texture_rg": @:privateAccess new EXT_texture_rg();
			case "EXT_texture_storage": @:privateAccess new EXT_texture_storage();
			case "EXT_texture_type_2_10_10_10_REV": @:privateAccess new EXT_texture_type_2_10_10_10_REV();
			case "EXT_unpack_subimage": @:privateAccess new EXT_unpack_subimage();
			case "FJ_shader_binary_GCCSO": @:privateAccess new FJ_shader_binary_GCCSO();
			case "IMG_multisampled_render_to_texture": @:privateAccess new IMG_multisampled_render_to_texture();
			case "IMG_program_binary": @:privateAccess new IMG_program_binary();
			case "IMG_read_format": @:privateAccess new IMG_read_format();
			case "IMG_shader_binary": @:privateAccess new IMG_shader_binary();
			case "IMG_texture_compression_pvrtc": @:privateAccess new IMG_texture_compression_pvrtc();
			case "KHR_debug": @:privateAccess new KHR_debug();
			case "KHR_texture_compression_astc_ldr": @:privateAccess new KHR_texture_compression_astc_ldr();
			case "NVX_gpu_memory_info": @:privateAccess new NVX_gpu_memory_info();
			case "NV_coverage_sample": @:privateAccess new NV_coverage_sample();
			case "NV_depth_nonlinear": @:privateAccess new NV_depth_nonlinear();
			case "NV_draw_buffers": @:privateAccess new NV_draw_buffers();
			case "NV_fbo_color_attachments": @:privateAccess new NV_fbo_color_attachments();
			case "NV_fence": @:privateAccess new NV_fence();
			case "NV_read_buffer": @:privateAccess new NV_read_buffer();
			case "NV_read_buffer_front": @:privateAccess new NV_read_buffer_front();
			case "NV_read_depth": @:privateAccess new NV_read_depth();
			case "NV_read_depth_stencil": @:privateAccess new NV_read_depth_stencil();
			case "NV_read_stencil": @:privateAccess new NV_read_stencil();
			case "NV_texture_compression_s3tc_update": @:privateAccess new NV_texture_compression_s3tc_update();
			case "NV_texture_npot_2D_mipmap": @:privateAccess new NV_texture_npot_2D_mipmap();
			case "OES_EGL_image": @:privateAccess new OES_EGL_image();
			case "OES_EGL_image_external": @:privateAccess new OES_EGL_image_external();
			case "OES_compressed_ETC1_RGB8_texture": @:privateAccess new OES_compressed_ETC1_RGB8_texture();
			case "OES_compressed_paletted_texture": @:privateAccess new OES_compressed_paletted_texture();
			case "OES_depth24": @:privateAccess new OES_depth24();
			case "OES_depth32": @:privateAccess new OES_depth32();
			case "OES_depth_texture": @:privateAccess new OES_depth_texture();
			case "OES_element_index_uint": @:privateAccess new OES_element_index_uint();
			case "OES_get_program_binary": @:privateAccess new OES_get_program_binary();
			case "OES_mapbuffer": @:privateAccess new OES_mapbuffer();
			case "OES_packed_depth_stencil": @:privateAccess new OES_packed_depth_stencil();
			case "OES_required_internalformat": @:privateAccess new OES_required_internalformat();
			case "OES_rgb8_rgba8": @:privateAccess new OES_rgb8_rgba8();
			case "OES_standard_derivatives": @:privateAccess new OES_standard_derivatives();
			case "OES_stencil1": @:privateAccess new OES_stencil1();
			case "OES_stencil4": @:privateAccess new OES_stencil4();
			case "OES_surfaceless_context": @:privateAccess new OES_surfaceless_context();
			case "OES_texture_3D": @:privateAccess new OES_texture_3D();
			case "OES_texture_float": @:privateAccess new OES_texture_float();
			case "OES_texture_float_linear": @:privateAccess new OES_texture_float_linear();
			case "OES_texture_half_float": @:privateAccess new OES_texture_half_float();
			case "OES_texture_half_float_linear": @:privateAccess new OES_texture_half_float_linear();
			case "OES_texture_npot": @:privateAccess new OES_texture_npot();
			case "OES_vertex_array_object": @:privateAccess new OES_vertex_array_object(context);
			case "OES_vertex_half_float": @:privateAccess new OES_vertex_half_float();
			case "OES_vertex_type_10_10_10_2": @:privateAccess new OES_vertex_type_10_10_10_2();
			case "QCOM_alpha_test": @:privateAccess new QCOM_alpha_test();
			case "QCOM_binning_control": @:privateAccess new QCOM_binning_control();
			case "QCOM_driver_control": @:privateAccess new QCOM_driver_control();
			case "QCOM_extended_get": @:privateAccess new QCOM_extended_get();
			case "QCOM_extended_get2": @:privateAccess new QCOM_extended_get2();
			case "QCOM_perfmon_global_mode": @:privateAccess new QCOM_perfmon_global_mode();
			case "QCOM_tiled_rendering": @:privateAccess new QCOM_tiled_rendering();
			case "QCOM_writeonly_rendering": @:privateAccess new QCOM_writeonly_rendering();
			case "VIV_shader_binary": @:privateAccess new VIV_shader_binary();
			default: null;
		};
	}
}
#end
