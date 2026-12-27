package lime._internal.backend.native;

#if (openfl_flight_native_host && (hl || cpp))
import haxe.Int64;
import lime._internal.flight.NativeGLCommands;
import lime._internal.flight.NativeGLCommands.NativeGLUniformKind;
import lime._internal.flight.NativeGLObject.NativeGLObjectType;
import lime.graphics.OpenGLRenderContext;
import lime.graphics.RenderContextType;
import lime.graphics.opengl.GL;
import lime.graphics.opengl.GL.GLObject;
import lime.graphics.opengl.GLActiveInfo;
import lime.graphics.opengl.GLContextAttributes;
import lime.graphics.opengl.GLBuffer;
import lime.graphics.opengl.GLFramebuffer;
import lime.graphics.opengl.GLProgram;
import lime.graphics.opengl.GLQuery;
import lime.graphics.opengl.GLRenderbuffer;
import lime.graphics.opengl.GLSampler;
import lime.graphics.opengl.GLShaderPrecisionFormat;
import lime.graphics.opengl.GLSync;
import lime.graphics.opengl.GLShader;
import lime.graphics.opengl.GLTransformFeedback;
import lime.graphics.opengl.GLTexture;
import lime.graphics.opengl.GLUniformLocation;
import lime.graphics.opengl.GLVertexArrayObject;
import haxe.io.Bytes;
import lime.utils.DataPointer;
import lime.utils.Float32Array;
import lime.utils.UInt32Array;
import lime.utils.Int32Array;
import lime.graphics.opengl.ext.NativeGLExtensions;

@:transitive
@:noCompletion
abstract NativeOpenGLRenderContext(NativeGLCommands) from NativeGLCommands to NativeGLCommands
{
	// Lime 8.4's GL constants, which its native context declares as fields
	public var DEPTH_BUFFER_BIT(get, never):Int;

	private inline function get_DEPTH_BUFFER_BIT():Int return 0x00000100;

	public var STENCIL_BUFFER_BIT(get, never):Int;

	private inline function get_STENCIL_BUFFER_BIT():Int return 0x00000400;

	public var COLOR_BUFFER_BIT(get, never):Int;

	private inline function get_COLOR_BUFFER_BIT():Int return 0x00004000;

	public var POINTS(get, never):Int;

	private inline function get_POINTS():Int return 0x0000;

	public var LINES(get, never):Int;

	private inline function get_LINES():Int return 0x0001;

	public var LINE_LOOP(get, never):Int;

	private inline function get_LINE_LOOP():Int return 0x0002;

	public var LINE_STRIP(get, never):Int;

	private inline function get_LINE_STRIP():Int return 0x0003;

	public var TRIANGLES(get, never):Int;

	private inline function get_TRIANGLES():Int return 0x0004;

	public var TRIANGLE_STRIP(get, never):Int;

	private inline function get_TRIANGLE_STRIP():Int return 0x0005;

	public var TRIANGLE_FAN(get, never):Int;

	private inline function get_TRIANGLE_FAN():Int return 0x0006;

	public var ZERO(get, never):Int;

	private inline function get_ZERO():Int return 0;

	public var ONE(get, never):Int;

	private inline function get_ONE():Int return 1;

	public var SRC_COLOR(get, never):Int;

	private inline function get_SRC_COLOR():Int return 0x0300;

	public var ONE_MINUS_SRC_COLOR(get, never):Int;

	private inline function get_ONE_MINUS_SRC_COLOR():Int return 0x0301;

	public var SRC_ALPHA(get, never):Int;

	private inline function get_SRC_ALPHA():Int return 0x0302;

	public var ONE_MINUS_SRC_ALPHA(get, never):Int;

	private inline function get_ONE_MINUS_SRC_ALPHA():Int return 0x0303;

	public var DST_ALPHA(get, never):Int;

	private inline function get_DST_ALPHA():Int return 0x0304;

	public var ONE_MINUS_DST_ALPHA(get, never):Int;

	private inline function get_ONE_MINUS_DST_ALPHA():Int return 0x0305;

	public var DST_COLOR(get, never):Int;

	private inline function get_DST_COLOR():Int return 0x0306;

	public var ONE_MINUS_DST_COLOR(get, never):Int;

	private inline function get_ONE_MINUS_DST_COLOR():Int return 0x0307;

	public var SRC_ALPHA_SATURATE(get, never):Int;

	private inline function get_SRC_ALPHA_SATURATE():Int return 0x0308;

	public var FUNC_ADD(get, never):Int;

	private inline function get_FUNC_ADD():Int return 0x8006;

	public var BLEND_EQUATION(get, never):Int;

	private inline function get_BLEND_EQUATION():Int return 0x8009;

	public var BLEND_EQUATION_RGB(get, never):Int;

	private inline function get_BLEND_EQUATION_RGB():Int return 0x8009;

	public var BLEND_EQUATION_ALPHA(get, never):Int;

	private inline function get_BLEND_EQUATION_ALPHA():Int return 0x883D;

	public var FUNC_SUBTRACT(get, never):Int;

	private inline function get_FUNC_SUBTRACT():Int return 0x800A;

	public var FUNC_REVERSE_SUBTRACT(get, never):Int;

	private inline function get_FUNC_REVERSE_SUBTRACT():Int return 0x800B;

	public var BLEND_DST_RGB(get, never):Int;

	private inline function get_BLEND_DST_RGB():Int return 0x80C8;

	public var BLEND_SRC_RGB(get, never):Int;

	private inline function get_BLEND_SRC_RGB():Int return 0x80C9;

	public var BLEND_DST_ALPHA(get, never):Int;

	private inline function get_BLEND_DST_ALPHA():Int return 0x80CA;

	public var BLEND_SRC_ALPHA(get, never):Int;

	private inline function get_BLEND_SRC_ALPHA():Int return 0x80CB;

	public var CONSTANT_COLOR(get, never):Int;

	private inline function get_CONSTANT_COLOR():Int return 0x8001;

	public var ONE_MINUS_CONSTANT_COLOR(get, never):Int;

	private inline function get_ONE_MINUS_CONSTANT_COLOR():Int return 0x8002;

	public var CONSTANT_ALPHA(get, never):Int;

	private inline function get_CONSTANT_ALPHA():Int return 0x8003;

	public var ONE_MINUS_CONSTANT_ALPHA(get, never):Int;

	private inline function get_ONE_MINUS_CONSTANT_ALPHA():Int return 0x8004;

	public var BLEND_COLOR(get, never):Int;

	private inline function get_BLEND_COLOR():Int return 0x8005;

	public var ARRAY_BUFFER(get, never):Int;

	private inline function get_ARRAY_BUFFER():Int return 0x8892;

	public var ELEMENT_ARRAY_BUFFER(get, never):Int;

	private inline function get_ELEMENT_ARRAY_BUFFER():Int return 0x8893;

	public var ARRAY_BUFFER_BINDING(get, never):Int;

	private inline function get_ARRAY_BUFFER_BINDING():Int return 0x8894;

	public var ELEMENT_ARRAY_BUFFER_BINDING(get, never):Int;

	private inline function get_ELEMENT_ARRAY_BUFFER_BINDING():Int return 0x8895;

	public var STREAM_DRAW(get, never):Int;

	private inline function get_STREAM_DRAW():Int return 0x88E0;

	public var STATIC_DRAW(get, never):Int;

	private inline function get_STATIC_DRAW():Int return 0x88E4;

	public var DYNAMIC_DRAW(get, never):Int;

	private inline function get_DYNAMIC_DRAW():Int return 0x88E8;

	public var BUFFER_SIZE(get, never):Int;

	private inline function get_BUFFER_SIZE():Int return 0x8764;

	public var BUFFER_USAGE(get, never):Int;

	private inline function get_BUFFER_USAGE():Int return 0x8765;

	public var CURRENT_VERTEX_ATTRIB(get, never):Int;

	private inline function get_CURRENT_VERTEX_ATTRIB():Int return 0x8626;

	public var FRONT(get, never):Int;

	private inline function get_FRONT():Int return 0x0404;

	public var BACK(get, never):Int;

	private inline function get_BACK():Int return 0x0405;

	public var FRONT_AND_BACK(get, never):Int;

	private inline function get_FRONT_AND_BACK():Int return 0x0408;

	public var TEXTURE_2D(get, never):Int;

	private inline function get_TEXTURE_2D():Int return 0x0DE1;

	public var CULL_FACE(get, never):Int;

	private inline function get_CULL_FACE():Int return 0x0B44;

	public var BLEND(get, never):Int;

	private inline function get_BLEND():Int return 0x0BE2;

	public var DITHER(get, never):Int;

	private inline function get_DITHER():Int return 0x0BD0;

	public var STENCIL_TEST(get, never):Int;

	private inline function get_STENCIL_TEST():Int return 0x0B90;

	public var DEPTH_TEST(get, never):Int;

	private inline function get_DEPTH_TEST():Int return 0x0B71;

	public var SCISSOR_TEST(get, never):Int;

	private inline function get_SCISSOR_TEST():Int return 0x0C11;

	public var POLYGON_OFFSET_FILL(get, never):Int;

	private inline function get_POLYGON_OFFSET_FILL():Int return 0x8037;

	public var POINT(get, never):Int;

	private inline function get_POINT():Int return 0x1B00;

	public var LINE(get, never):Int;

	private inline function get_LINE():Int return 0x1B01;

	public var FILL(get, never):Int;

	private inline function get_FILL():Int return 0x1B02;

	public var POLYGON_MODE(get, never):Int;

	private inline function get_POLYGON_MODE():Int return 0x0B40;

	public var SAMPLE_ALPHA_TO_COVERAGE(get, never):Int;

	private inline function get_SAMPLE_ALPHA_TO_COVERAGE():Int return 0x809E;

	public var SAMPLE_COVERAGE(get, never):Int;

	private inline function get_SAMPLE_COVERAGE():Int return 0x80A0;

	public var NO_ERROR(get, never):Int;

	private inline function get_NO_ERROR():Int return 0;

	public var INVALID_ENUM(get, never):Int;

	private inline function get_INVALID_ENUM():Int return 0x0500;

	public var INVALID_VALUE(get, never):Int;

	private inline function get_INVALID_VALUE():Int return 0x0501;

	public var INVALID_OPERATION(get, never):Int;

	private inline function get_INVALID_OPERATION():Int return 0x0502;

	public var OUT_OF_MEMORY(get, never):Int;

	private inline function get_OUT_OF_MEMORY():Int return 0x0505;

	public var CW(get, never):Int;

	private inline function get_CW():Int return 0x0900;

	public var CCW(get, never):Int;

	private inline function get_CCW():Int return 0x0901;

	public var LINE_WIDTH(get, never):Int;

	private inline function get_LINE_WIDTH():Int return 0x0B21;

	public var ALIASED_POINT_SIZE_RANGE(get, never):Int;

	private inline function get_ALIASED_POINT_SIZE_RANGE():Int return 0x846D;

	public var ALIASED_LINE_WIDTH_RANGE(get, never):Int;

	private inline function get_ALIASED_LINE_WIDTH_RANGE():Int return 0x846E;

	public var CULL_FACE_MODE(get, never):Int;

	private inline function get_CULL_FACE_MODE():Int return 0x0B45;

	public var FRONT_FACE(get, never):Int;

	private inline function get_FRONT_FACE():Int return 0x0B46;

	public var DEPTH_RANGE(get, never):Int;

	private inline function get_DEPTH_RANGE():Int return 0x0B70;

	public var DEPTH_WRITEMASK(get, never):Int;

	private inline function get_DEPTH_WRITEMASK():Int return 0x0B72;

	public var DEPTH_CLEAR_VALUE(get, never):Int;

	private inline function get_DEPTH_CLEAR_VALUE():Int return 0x0B73;

	public var DEPTH_FUNC(get, never):Int;

	private inline function get_DEPTH_FUNC():Int return 0x0B74;

	public var STENCIL_CLEAR_VALUE(get, never):Int;

	private inline function get_STENCIL_CLEAR_VALUE():Int return 0x0B91;

	public var STENCIL_FUNC(get, never):Int;

	private inline function get_STENCIL_FUNC():Int return 0x0B92;

	public var STENCIL_FAIL(get, never):Int;

	private inline function get_STENCIL_FAIL():Int return 0x0B94;

	public var STENCIL_PASS_DEPTH_FAIL(get, never):Int;

	private inline function get_STENCIL_PASS_DEPTH_FAIL():Int return 0x0B95;

	public var STENCIL_PASS_DEPTH_PASS(get, never):Int;

	private inline function get_STENCIL_PASS_DEPTH_PASS():Int return 0x0B96;

	public var STENCIL_REF(get, never):Int;

	private inline function get_STENCIL_REF():Int return 0x0B97;

	public var STENCIL_VALUE_MASK(get, never):Int;

	private inline function get_STENCIL_VALUE_MASK():Int return 0x0B93;

	public var STENCIL_WRITEMASK(get, never):Int;

	private inline function get_STENCIL_WRITEMASK():Int return 0x0B98;

	public var STENCIL_BACK_FUNC(get, never):Int;

	private inline function get_STENCIL_BACK_FUNC():Int return 0x8800;

	public var STENCIL_BACK_FAIL(get, never):Int;

	private inline function get_STENCIL_BACK_FAIL():Int return 0x8801;

	public var STENCIL_BACK_PASS_DEPTH_FAIL(get, never):Int;

	private inline function get_STENCIL_BACK_PASS_DEPTH_FAIL():Int return 0x8802;

	public var STENCIL_BACK_PASS_DEPTH_PASS(get, never):Int;

	private inline function get_STENCIL_BACK_PASS_DEPTH_PASS():Int return 0x8803;

	public var STENCIL_BACK_REF(get, never):Int;

	private inline function get_STENCIL_BACK_REF():Int return 0x8CA3;

	public var STENCIL_BACK_VALUE_MASK(get, never):Int;

	private inline function get_STENCIL_BACK_VALUE_MASK():Int return 0x8CA4;

	public var STENCIL_BACK_WRITEMASK(get, never):Int;

	private inline function get_STENCIL_BACK_WRITEMASK():Int return 0x8CA5;

	public var VIEWPORT(get, never):Int;

	private inline function get_VIEWPORT():Int return 0x0BA2;

	public var SCISSOR_BOX(get, never):Int;

	private inline function get_SCISSOR_BOX():Int return 0x0C10;

	public var COLOR_CLEAR_VALUE(get, never):Int;

	private inline function get_COLOR_CLEAR_VALUE():Int return 0x0C22;

	public var COLOR_WRITEMASK(get, never):Int;

	private inline function get_COLOR_WRITEMASK():Int return 0x0C23;

	public var UNPACK_ALIGNMENT(get, never):Int;

	private inline function get_UNPACK_ALIGNMENT():Int return 0x0CF5;

	public var PACK_ALIGNMENT(get, never):Int;

	private inline function get_PACK_ALIGNMENT():Int return 0x0D05;

	public var MAX_TEXTURE_SIZE(get, never):Int;

	private inline function get_MAX_TEXTURE_SIZE():Int return 0x0D33;

	public var MAX_VIEWPORT_DIMS(get, never):Int;

	private inline function get_MAX_VIEWPORT_DIMS():Int return 0x0D3A;

	public var SUBPIXEL_BITS(get, never):Int;

	private inline function get_SUBPIXEL_BITS():Int return 0x0D50;

	public var RED_BITS(get, never):Int;

	private inline function get_RED_BITS():Int return 0x0D52;

	public var GREEN_BITS(get, never):Int;

	private inline function get_GREEN_BITS():Int return 0x0D53;

	public var BLUE_BITS(get, never):Int;

	private inline function get_BLUE_BITS():Int return 0x0D54;

	public var ALPHA_BITS(get, never):Int;

	private inline function get_ALPHA_BITS():Int return 0x0D55;

	public var DEPTH_BITS(get, never):Int;

	private inline function get_DEPTH_BITS():Int return 0x0D56;

	public var STENCIL_BITS(get, never):Int;

	private inline function get_STENCIL_BITS():Int return 0x0D57;

	public var POLYGON_OFFSET_UNITS(get, never):Int;

	private inline function get_POLYGON_OFFSET_UNITS():Int return 0x2A00;

	public var POLYGON_OFFSET_FACTOR(get, never):Int;

	private inline function get_POLYGON_OFFSET_FACTOR():Int return 0x8038;

	public var TEXTURE_BINDING_2D(get, never):Int;

	private inline function get_TEXTURE_BINDING_2D():Int return 0x8069;

	public var SAMPLE_BUFFERS(get, never):Int;

	private inline function get_SAMPLE_BUFFERS():Int return 0x80A8;

	public var SAMPLES(get, never):Int;

	private inline function get_SAMPLES():Int return 0x80A9;

	public var SAMPLE_COVERAGE_VALUE(get, never):Int;

	private inline function get_SAMPLE_COVERAGE_VALUE():Int return 0x80AA;

	public var SAMPLE_COVERAGE_INVERT(get, never):Int;

	private inline function get_SAMPLE_COVERAGE_INVERT():Int return 0x80AB;

	public var NUM_COMPRESSED_TEXTURE_FORMATS(get, never):Int;

	private inline function get_NUM_COMPRESSED_TEXTURE_FORMATS():Int return 0x86A2;

	public var COMPRESSED_TEXTURE_FORMATS(get, never):Int;

	private inline function get_COMPRESSED_TEXTURE_FORMATS():Int return 0x86A3;

	public var DONT_CARE(get, never):Int;

	private inline function get_DONT_CARE():Int return 0x1100;

	public var FASTEST(get, never):Int;

	private inline function get_FASTEST():Int return 0x1101;

	public var NICEST(get, never):Int;

	private inline function get_NICEST():Int return 0x1102;

	public var GENERATE_MIPMAP_HINT(get, never):Int;

	private inline function get_GENERATE_MIPMAP_HINT():Int return 0x8192;

	public var BYTE(get, never):Int;

	private inline function get_BYTE():Int return 0x1400;

	public var UNSIGNED_BYTE(get, never):Int;

	private inline function get_UNSIGNED_BYTE():Int return 0x1401;

	public var SHORT(get, never):Int;

	private inline function get_SHORT():Int return 0x1402;

	public var UNSIGNED_SHORT(get, never):Int;

	private inline function get_UNSIGNED_SHORT():Int return 0x1403;

	public var INT(get, never):Int;

	private inline function get_INT():Int return 0x1404;

	public var UNSIGNED_INT(get, never):Int;

	private inline function get_UNSIGNED_INT():Int return 0x1405;

	public var FLOAT(get, never):Int;

	private inline function get_FLOAT():Int return 0x1406;

	public var FIXED(get, never):Int;

	private inline function get_FIXED():Int return 0x0140C;

	public var DEPTH_COMPONENT(get, never):Int;

	private inline function get_DEPTH_COMPONENT():Int return 0x1902;

	public var ALPHA(get, never):Int;

	private inline function get_ALPHA():Int return 0x1906;

	public var RGB(get, never):Int;

	private inline function get_RGB():Int return 0x1907;

	public var RGBA(get, never):Int;

	private inline function get_RGBA():Int return 0x1908;

	public var LUMINANCE(get, never):Int;

	private inline function get_LUMINANCE():Int return 0x1909;

	public var LUMINANCE_ALPHA(get, never):Int;

	private inline function get_LUMINANCE_ALPHA():Int return 0x190A;

	public var UNSIGNED_SHORT_4_4_4_4(get, never):Int;

	private inline function get_UNSIGNED_SHORT_4_4_4_4():Int return 0x8033;

	public var UNSIGNED_SHORT_5_5_5_1(get, never):Int;

	private inline function get_UNSIGNED_SHORT_5_5_5_1():Int return 0x8034;

	public var UNSIGNED_SHORT_5_6_5(get, never):Int;

	private inline function get_UNSIGNED_SHORT_5_6_5():Int return 0x8363;

	public var FRAGMENT_SHADER(get, never):Int;

	private inline function get_FRAGMENT_SHADER():Int return 0x8B30;

	public var VERTEX_SHADER(get, never):Int;

	private inline function get_VERTEX_SHADER():Int return 0x8B31;

	public var MAX_VERTEX_ATTRIBS(get, never):Int;

	private inline function get_MAX_VERTEX_ATTRIBS():Int return 0x8869;

	public var MAX_VERTEX_UNIFORM_VECTORS(get, never):Int;

	private inline function get_MAX_VERTEX_UNIFORM_VECTORS():Int return 0x8DFB;

	public var MAX_VARYING_VECTORS(get, never):Int;

	private inline function get_MAX_VARYING_VECTORS():Int return 0x8DFC;

	public var MAX_COMBINED_TEXTURE_IMAGE_UNITS(get, never):Int;

	private inline function get_MAX_COMBINED_TEXTURE_IMAGE_UNITS():Int return 0x8B4D;

	public var MAX_VERTEX_TEXTURE_IMAGE_UNITS(get, never):Int;

	private inline function get_MAX_VERTEX_TEXTURE_IMAGE_UNITS():Int return 0x8B4C;

	public var MAX_TEXTURE_IMAGE_UNITS(get, never):Int;

	private inline function get_MAX_TEXTURE_IMAGE_UNITS():Int return 0x8872;

	public var MAX_FRAGMENT_UNIFORM_VECTORS(get, never):Int;

	private inline function get_MAX_FRAGMENT_UNIFORM_VECTORS():Int return 0x8DFD;

	public var SHADER_TYPE(get, never):Int;

	private inline function get_SHADER_TYPE():Int return 0x8B4F;

	public var DELETE_STATUS(get, never):Int;

	private inline function get_DELETE_STATUS():Int return 0x8B80;

	public var LINK_STATUS(get, never):Int;

	private inline function get_LINK_STATUS():Int return 0x8B82;

	public var VALIDATE_STATUS(get, never):Int;

	private inline function get_VALIDATE_STATUS():Int return 0x8B83;

	public var ATTACHED_SHADERS(get, never):Int;

	private inline function get_ATTACHED_SHADERS():Int return 0x8B85;

	public var ACTIVE_UNIFORMS(get, never):Int;

	private inline function get_ACTIVE_UNIFORMS():Int return 0x8B86;

	public var ACTIVE_UNIFORMS_MAX_LENGTH(get, never):Int;

	private inline function get_ACTIVE_UNIFORMS_MAX_LENGTH():Int return 0x8B87;

	public var ACTIVE_ATTRIBUTES(get, never):Int;

	private inline function get_ACTIVE_ATTRIBUTES():Int return 0x8B89;

	public var ACTIVE_ATTRIBUTES_MAX_LENGTH(get, never):Int;

	private inline function get_ACTIVE_ATTRIBUTES_MAX_LENGTH():Int return 0x8B8A;

	public var SHADING_LANGUAGE_VERSION(get, never):Int;

	private inline function get_SHADING_LANGUAGE_VERSION():Int return 0x8B8C;

	public var CURRENT_PROGRAM(get, never):Int;

	private inline function get_CURRENT_PROGRAM():Int return 0x8B8D;

	public var NEVER(get, never):Int;

	private inline function get_NEVER():Int return 0x0200;

	public var LESS(get, never):Int;

	private inline function get_LESS():Int return 0x0201;

	public var EQUAL(get, never):Int;

	private inline function get_EQUAL():Int return 0x0202;

	public var LEQUAL(get, never):Int;

	private inline function get_LEQUAL():Int return 0x0203;

	public var GREATER(get, never):Int;

	private inline function get_GREATER():Int return 0x0204;

	public var NOTEQUAL(get, never):Int;

	private inline function get_NOTEQUAL():Int return 0x0205;

	public var GEQUAL(get, never):Int;

	private inline function get_GEQUAL():Int return 0x0206;

	public var ALWAYS(get, never):Int;

	private inline function get_ALWAYS():Int return 0x0207;

	public var KEEP(get, never):Int;

	private inline function get_KEEP():Int return 0x1E00;

	public var REPLACE(get, never):Int;

	private inline function get_REPLACE():Int return 0x1E01;

	public var INCR(get, never):Int;

	private inline function get_INCR():Int return 0x1E02;

	public var DECR(get, never):Int;

	private inline function get_DECR():Int return 0x1E03;

	public var INVERT(get, never):Int;

	private inline function get_INVERT():Int return 0x150A;

	public var INCR_WRAP(get, never):Int;

	private inline function get_INCR_WRAP():Int return 0x8507;

	public var DECR_WRAP(get, never):Int;

	private inline function get_DECR_WRAP():Int return 0x8508;

	public var VENDOR(get, never):Int;

	private inline function get_VENDOR():Int return 0x1F00;

	public var RENDERER(get, never):Int;

	private inline function get_RENDERER():Int return 0x1F01;

	public var VERSION(get, never):Int;

	private inline function get_VERSION():Int return 0x1F02;

	public var EXTENSIONS(get, never):Int;

	private inline function get_EXTENSIONS():Int return 0x1F03;

	public var NEAREST(get, never):Int;

	private inline function get_NEAREST():Int return 0x2600;

	public var LINEAR(get, never):Int;

	private inline function get_LINEAR():Int return 0x2601;

	public var NEAREST_MIPMAP_NEAREST(get, never):Int;

	private inline function get_NEAREST_MIPMAP_NEAREST():Int return 0x2700;

	public var LINEAR_MIPMAP_NEAREST(get, never):Int;

	private inline function get_LINEAR_MIPMAP_NEAREST():Int return 0x2701;

	public var NEAREST_MIPMAP_LINEAR(get, never):Int;

	private inline function get_NEAREST_MIPMAP_LINEAR():Int return 0x2702;

	public var LINEAR_MIPMAP_LINEAR(get, never):Int;

	private inline function get_LINEAR_MIPMAP_LINEAR():Int return 0x2703;

	public var TEXTURE_MAG_FILTER(get, never):Int;

	private inline function get_TEXTURE_MAG_FILTER():Int return 0x2800;

	public var TEXTURE_MIN_FILTER(get, never):Int;

	private inline function get_TEXTURE_MIN_FILTER():Int return 0x2801;

	public var TEXTURE_WRAP_S(get, never):Int;

	private inline function get_TEXTURE_WRAP_S():Int return 0x2802;

	public var TEXTURE_WRAP_T(get, never):Int;

	private inline function get_TEXTURE_WRAP_T():Int return 0x2803;

	public var TEXTURE(get, never):Int;

	private inline function get_TEXTURE():Int return 0x1702;

	public var TEXTURE_CUBE_MAP(get, never):Int;

	private inline function get_TEXTURE_CUBE_MAP():Int return 0x8513;

	public var TEXTURE_BINDING_CUBE_MAP(get, never):Int;

	private inline function get_TEXTURE_BINDING_CUBE_MAP():Int return 0x8514;

	public var TEXTURE_CUBE_MAP_POSITIVE_X(get, never):Int;

	private inline function get_TEXTURE_CUBE_MAP_POSITIVE_X():Int return 0x8515;

	public var TEXTURE_CUBE_MAP_NEGATIVE_X(get, never):Int;

	private inline function get_TEXTURE_CUBE_MAP_NEGATIVE_X():Int return 0x8516;

	public var TEXTURE_CUBE_MAP_POSITIVE_Y(get, never):Int;

	private inline function get_TEXTURE_CUBE_MAP_POSITIVE_Y():Int return 0x8517;

	public var TEXTURE_CUBE_MAP_NEGATIVE_Y(get, never):Int;

	private inline function get_TEXTURE_CUBE_MAP_NEGATIVE_Y():Int return 0x8518;

	public var TEXTURE_CUBE_MAP_POSITIVE_Z(get, never):Int;

	private inline function get_TEXTURE_CUBE_MAP_POSITIVE_Z():Int return 0x8519;

	public var TEXTURE_CUBE_MAP_NEGATIVE_Z(get, never):Int;

	private inline function get_TEXTURE_CUBE_MAP_NEGATIVE_Z():Int return 0x851A;

	public var MAX_CUBE_MAP_TEXTURE_SIZE(get, never):Int;

	private inline function get_MAX_CUBE_MAP_TEXTURE_SIZE():Int return 0x851C;

	public var TEXTURE0(get, never):Int;

	private inline function get_TEXTURE0():Int return 0x84C0;

	public var TEXTURE1(get, never):Int;

	private inline function get_TEXTURE1():Int return 0x84C1;

	public var TEXTURE2(get, never):Int;

	private inline function get_TEXTURE2():Int return 0x84C2;

	public var TEXTURE3(get, never):Int;

	private inline function get_TEXTURE3():Int return 0x84C3;

	public var TEXTURE4(get, never):Int;

	private inline function get_TEXTURE4():Int return 0x84C4;

	public var TEXTURE5(get, never):Int;

	private inline function get_TEXTURE5():Int return 0x84C5;

	public var TEXTURE6(get, never):Int;

	private inline function get_TEXTURE6():Int return 0x84C6;

	public var TEXTURE7(get, never):Int;

	private inline function get_TEXTURE7():Int return 0x84C7;

	public var TEXTURE8(get, never):Int;

	private inline function get_TEXTURE8():Int return 0x84C8;

	public var TEXTURE9(get, never):Int;

	private inline function get_TEXTURE9():Int return 0x84C9;

	public var TEXTURE10(get, never):Int;

	private inline function get_TEXTURE10():Int return 0x84CA;

	public var TEXTURE11(get, never):Int;

	private inline function get_TEXTURE11():Int return 0x84CB;

	public var TEXTURE12(get, never):Int;

	private inline function get_TEXTURE12():Int return 0x84CC;

	public var TEXTURE13(get, never):Int;

	private inline function get_TEXTURE13():Int return 0x84CD;

	public var TEXTURE14(get, never):Int;

	private inline function get_TEXTURE14():Int return 0x84CE;

	public var TEXTURE15(get, never):Int;

	private inline function get_TEXTURE15():Int return 0x84CF;

	public var TEXTURE16(get, never):Int;

	private inline function get_TEXTURE16():Int return 0x84D0;

	public var TEXTURE17(get, never):Int;

	private inline function get_TEXTURE17():Int return 0x84D1;

	public var TEXTURE18(get, never):Int;

	private inline function get_TEXTURE18():Int return 0x84D2;

	public var TEXTURE19(get, never):Int;

	private inline function get_TEXTURE19():Int return 0x84D3;

	public var TEXTURE20(get, never):Int;

	private inline function get_TEXTURE20():Int return 0x84D4;

	public var TEXTURE21(get, never):Int;

	private inline function get_TEXTURE21():Int return 0x84D5;

	public var TEXTURE22(get, never):Int;

	private inline function get_TEXTURE22():Int return 0x84D6;

	public var TEXTURE23(get, never):Int;

	private inline function get_TEXTURE23():Int return 0x84D7;

	public var TEXTURE24(get, never):Int;

	private inline function get_TEXTURE24():Int return 0x84D8;

	public var TEXTURE25(get, never):Int;

	private inline function get_TEXTURE25():Int return 0x84D9;

	public var TEXTURE26(get, never):Int;

	private inline function get_TEXTURE26():Int return 0x84DA;

	public var TEXTURE27(get, never):Int;

	private inline function get_TEXTURE27():Int return 0x84DB;

	public var TEXTURE28(get, never):Int;

	private inline function get_TEXTURE28():Int return 0x84DC;

	public var TEXTURE29(get, never):Int;

	private inline function get_TEXTURE29():Int return 0x84DD;

	public var TEXTURE30(get, never):Int;

	private inline function get_TEXTURE30():Int return 0x84DE;

	public var TEXTURE31(get, never):Int;

	private inline function get_TEXTURE31():Int return 0x84DF;

	public var ACTIVE_TEXTURE(get, never):Int;

	private inline function get_ACTIVE_TEXTURE():Int return 0x84E0;

	public var REPEAT(get, never):Int;

	private inline function get_REPEAT():Int return 0x2901;

	public var CLAMP_TO_EDGE(get, never):Int;

	private inline function get_CLAMP_TO_EDGE():Int return 0x812F;

	public var MIRRORED_REPEAT(get, never):Int;

	private inline function get_MIRRORED_REPEAT():Int return 0x8370;

	public var FLOAT_VEC2(get, never):Int;

	private inline function get_FLOAT_VEC2():Int return 0x8B50;

	public var FLOAT_VEC3(get, never):Int;

	private inline function get_FLOAT_VEC3():Int return 0x8B51;

	public var FLOAT_VEC4(get, never):Int;

	private inline function get_FLOAT_VEC4():Int return 0x8B52;

	public var INT_VEC2(get, never):Int;

	private inline function get_INT_VEC2():Int return 0x8B53;

	public var INT_VEC3(get, never):Int;

	private inline function get_INT_VEC3():Int return 0x8B54;

	public var INT_VEC4(get, never):Int;

	private inline function get_INT_VEC4():Int return 0x8B55;

	public var BOOL(get, never):Int;

	private inline function get_BOOL():Int return 0x8B56;

	public var BOOL_VEC2(get, never):Int;

	private inline function get_BOOL_VEC2():Int return 0x8B57;

	public var BOOL_VEC3(get, never):Int;

	private inline function get_BOOL_VEC3():Int return 0x8B58;

	public var BOOL_VEC4(get, never):Int;

	private inline function get_BOOL_VEC4():Int return 0x8B59;

	public var FLOAT_MAT2(get, never):Int;

	private inline function get_FLOAT_MAT2():Int return 0x8B5A;

	public var FLOAT_MAT3(get, never):Int;

	private inline function get_FLOAT_MAT3():Int return 0x8B5B;

	public var FLOAT_MAT4(get, never):Int;

	private inline function get_FLOAT_MAT4():Int return 0x8B5C;

	public var SAMPLER_2D(get, never):Int;

	private inline function get_SAMPLER_2D():Int return 0x8B5E;

	public var SAMPLER_CUBE(get, never):Int;

	private inline function get_SAMPLER_CUBE():Int return 0x8B60;

	public var VERTEX_ATTRIB_ARRAY_ENABLED(get, never):Int;

	private inline function get_VERTEX_ATTRIB_ARRAY_ENABLED():Int return 0x8622;

	public var VERTEX_ATTRIB_ARRAY_SIZE(get, never):Int;

	private inline function get_VERTEX_ATTRIB_ARRAY_SIZE():Int return 0x8623;

	public var VERTEX_ATTRIB_ARRAY_STRIDE(get, never):Int;

	private inline function get_VERTEX_ATTRIB_ARRAY_STRIDE():Int return 0x8624;

	public var VERTEX_ATTRIB_ARRAY_TYPE(get, never):Int;

	private inline function get_VERTEX_ATTRIB_ARRAY_TYPE():Int return 0x8625;

	public var VERTEX_ATTRIB_ARRAY_NORMALIZED(get, never):Int;

	private inline function get_VERTEX_ATTRIB_ARRAY_NORMALIZED():Int return 0x886A;

	public var VERTEX_ATTRIB_ARRAY_POINTER(get, never):Int;

	private inline function get_VERTEX_ATTRIB_ARRAY_POINTER():Int return 0x8645;

	public var VERTEX_ATTRIB_ARRAY_BUFFER_BINDING(get, never):Int;

	private inline function get_VERTEX_ATTRIB_ARRAY_BUFFER_BINDING():Int return 0x889F;

	public var IMPLEMENTATION_COLOR_READ_TYPE(get, never):Int;

	private inline function get_IMPLEMENTATION_COLOR_READ_TYPE():Int return 0x8B9A;

	public var IMPLEMENTATION_COLOR_READ_FORMAT(get, never):Int;

	private inline function get_IMPLEMENTATION_COLOR_READ_FORMAT():Int return 0x8B9B;

	public var VERTEX_PROGRAM_POINT_SIZE(get, never):Int;

	private inline function get_VERTEX_PROGRAM_POINT_SIZE():Int return 0x8642;

	public var POINT_SPRITE(get, never):Int;

	private inline function get_POINT_SPRITE():Int return 0x8861;

	public var COMPILE_STATUS(get, never):Int;

	private inline function get_COMPILE_STATUS():Int return 0x8B81;

	public var INFO_LOG_LENGTH(get, never):Int;

	private inline function get_INFO_LOG_LENGTH():Int return 0x8B84;

	public var SHADER_SOURCE_LENGTH(get, never):Int;

	private inline function get_SHADER_SOURCE_LENGTH():Int return 0x8B88;

	public var SHADER_COMPILER(get, never):Int;

	private inline function get_SHADER_COMPILER():Int return 0x8DFA;

	public var SHADER_BINARY_FORMATS(get, never):Int;

	private inline function get_SHADER_BINARY_FORMATS():Int return 0x8DF8;

	public var NUM_SHADER_BINARY_FORMATS(get, never):Int;

	private inline function get_NUM_SHADER_BINARY_FORMATS():Int return 0x8DF9;

	public var LOW_FLOAT(get, never):Int;

	private inline function get_LOW_FLOAT():Int return 0x8DF0;

	public var MEDIUM_FLOAT(get, never):Int;

	private inline function get_MEDIUM_FLOAT():Int return 0x8DF1;

	public var HIGH_FLOAT(get, never):Int;

	private inline function get_HIGH_FLOAT():Int return 0x8DF2;

	public var LOW_INT(get, never):Int;

	private inline function get_LOW_INT():Int return 0x8DF3;

	public var MEDIUM_INT(get, never):Int;

	private inline function get_MEDIUM_INT():Int return 0x8DF4;

	public var HIGH_INT(get, never):Int;

	private inline function get_HIGH_INT():Int return 0x8DF5;

	public var FRAMEBUFFER(get, never):Int;

	private inline function get_FRAMEBUFFER():Int return 0x8D40;

	public var RENDERBUFFER(get, never):Int;

	private inline function get_RENDERBUFFER():Int return 0x8D41;

	public var RGBA4(get, never):Int;

	private inline function get_RGBA4():Int return 0x8056;

	public var RGB5_A1(get, never):Int;

	private inline function get_RGB5_A1():Int return 0x8057;

	public var RGB565(get, never):Int;

	private inline function get_RGB565():Int return 0x8D62;

	public var DEPTH_COMPONENT16(get, never):Int;

	private inline function get_DEPTH_COMPONENT16():Int return 0x81A5;

	public var STENCIL_INDEX(get, never):Int;

	private inline function get_STENCIL_INDEX():Int return 0x1901;

	public var STENCIL_INDEX8(get, never):Int;

	private inline function get_STENCIL_INDEX8():Int return 0x8D48;

	public var DEPTH_STENCIL(get, never):Int;

	private inline function get_DEPTH_STENCIL():Int return 0x84F9;

	public var RENDERBUFFER_WIDTH(get, never):Int;

	private inline function get_RENDERBUFFER_WIDTH():Int return 0x8D42;

	public var RENDERBUFFER_HEIGHT(get, never):Int;

	private inline function get_RENDERBUFFER_HEIGHT():Int return 0x8D43;

	public var RENDERBUFFER_INTERNAL_FORMAT(get, never):Int;

	private inline function get_RENDERBUFFER_INTERNAL_FORMAT():Int return 0x8D44;

	public var RENDERBUFFER_RED_SIZE(get, never):Int;

	private inline function get_RENDERBUFFER_RED_SIZE():Int return 0x8D50;

	public var RENDERBUFFER_GREEN_SIZE(get, never):Int;

	private inline function get_RENDERBUFFER_GREEN_SIZE():Int return 0x8D51;

	public var RENDERBUFFER_BLUE_SIZE(get, never):Int;

	private inline function get_RENDERBUFFER_BLUE_SIZE():Int return 0x8D52;

	public var RENDERBUFFER_ALPHA_SIZE(get, never):Int;

	private inline function get_RENDERBUFFER_ALPHA_SIZE():Int return 0x8D53;

	public var RENDERBUFFER_DEPTH_SIZE(get, never):Int;

	private inline function get_RENDERBUFFER_DEPTH_SIZE():Int return 0x8D54;

	public var RENDERBUFFER_STENCIL_SIZE(get, never):Int;

	private inline function get_RENDERBUFFER_STENCIL_SIZE():Int return 0x8D55;

	public var FRAMEBUFFER_ATTACHMENT_OBJECT_TYPE(get, never):Int;

	private inline function get_FRAMEBUFFER_ATTACHMENT_OBJECT_TYPE():Int return 0x8CD0;

	public var FRAMEBUFFER_ATTACHMENT_OBJECT_NAME(get, never):Int;

	private inline function get_FRAMEBUFFER_ATTACHMENT_OBJECT_NAME():Int return 0x8CD1;

	public var FRAMEBUFFER_ATTACHMENT_TEXTURE_LEVEL(get, never):Int;

	private inline function get_FRAMEBUFFER_ATTACHMENT_TEXTURE_LEVEL():Int return 0x8CD2;

	public var FRAMEBUFFER_ATTACHMENT_TEXTURE_CUBE_MAP_FACE(get, never):Int;

	private inline function get_FRAMEBUFFER_ATTACHMENT_TEXTURE_CUBE_MAP_FACE():Int return 0x8CD3;

	public var COLOR_ATTACHMENT0(get, never):Int;

	private inline function get_COLOR_ATTACHMENT0():Int return 0x8CE0;

	public var DEPTH_ATTACHMENT(get, never):Int;

	private inline function get_DEPTH_ATTACHMENT():Int return 0x8D00;

	public var STENCIL_ATTACHMENT(get, never):Int;

	private inline function get_STENCIL_ATTACHMENT():Int return 0x8D20;

	public var DEPTH_STENCIL_ATTACHMENT(get, never):Int;

	private inline function get_DEPTH_STENCIL_ATTACHMENT():Int return 0x821A;

	public var NONE(get, never):Int;

	private inline function get_NONE():Int return 0;

	public var FRAMEBUFFER_COMPLETE(get, never):Int;

	private inline function get_FRAMEBUFFER_COMPLETE():Int return 0x8CD5;

	public var FRAMEBUFFER_INCOMPLETE_ATTACHMENT(get, never):Int;

	private inline function get_FRAMEBUFFER_INCOMPLETE_ATTACHMENT():Int return 0x8CD6;

	public var FRAMEBUFFER_INCOMPLETE_MISSING_ATTACHMENT(get, never):Int;

	private inline function get_FRAMEBUFFER_INCOMPLETE_MISSING_ATTACHMENT():Int return 0x8CD7;

	public var FRAMEBUFFER_INCOMPLETE_DIMENSIONS(get, never):Int;

	private inline function get_FRAMEBUFFER_INCOMPLETE_DIMENSIONS():Int return 0x8CD9;

	public var FRAMEBUFFER_UNSUPPORTED(get, never):Int;

	private inline function get_FRAMEBUFFER_UNSUPPORTED():Int return 0x8CDD;

	public var FRAMEBUFFER_BINDING(get, never):Int;

	private inline function get_FRAMEBUFFER_BINDING():Int return 0x8CA6;

	public var RENDERBUFFER_BINDING(get, never):Int;

	private inline function get_RENDERBUFFER_BINDING():Int return 0x8CA7;

	public var MAX_RENDERBUFFER_SIZE(get, never):Int;

	private inline function get_MAX_RENDERBUFFER_SIZE():Int return 0x84E8;

	public var INVALID_FRAMEBUFFER_OPERATION(get, never):Int;

	private inline function get_INVALID_FRAMEBUFFER_OPERATION():Int return 0x0506;

	public var UNPACK_FLIP_Y_WEBGL(get, never):Int;

	private inline function get_UNPACK_FLIP_Y_WEBGL():Int return 0x9240;

	public var UNPACK_PREMULTIPLY_ALPHA_WEBGL(get, never):Int;

	private inline function get_UNPACK_PREMULTIPLY_ALPHA_WEBGL():Int return 0x9241;

	public var CONTEXT_LOST_WEBGL(get, never):Int;

	private inline function get_CONTEXT_LOST_WEBGL():Int return 0x9242;

	public var UNPACK_COLORSPACE_CONVERSION_WEBGL(get, never):Int;

	private inline function get_UNPACK_COLORSPACE_CONVERSION_WEBGL():Int return 0x9243;

	public var BROWSER_DEFAULT_WEBGL(get, never):Int;

	private inline function get_BROWSER_DEFAULT_WEBGL():Int return 0x9244;

	public var READ_BUFFER(get, never):Int;

	private inline function get_READ_BUFFER():Int return 0x0C02;

	public var UNPACK_ROW_LENGTH(get, never):Int;

	private inline function get_UNPACK_ROW_LENGTH():Int return 0x0CF2;

	public var UNPACK_SKIP_ROWS(get, never):Int;

	private inline function get_UNPACK_SKIP_ROWS():Int return 0x0CF3;

	public var UNPACK_SKIP_PIXELS(get, never):Int;

	private inline function get_UNPACK_SKIP_PIXELS():Int return 0x0CF4;

	public var PACK_ROW_LENGTH(get, never):Int;

	private inline function get_PACK_ROW_LENGTH():Int return 0x0D02;

	public var PACK_SKIP_ROWS(get, never):Int;

	private inline function get_PACK_SKIP_ROWS():Int return 0x0D03;

	public var PACK_SKIP_PIXELS(get, never):Int;

	private inline function get_PACK_SKIP_PIXELS():Int return 0x0D04;

	public var TEXTURE_BINDING_3D(get, never):Int;

	private inline function get_TEXTURE_BINDING_3D():Int return 0x806A;

	public var UNPACK_SKIP_IMAGES(get, never):Int;

	private inline function get_UNPACK_SKIP_IMAGES():Int return 0x806D;

	public var UNPACK_IMAGE_HEIGHT(get, never):Int;

	private inline function get_UNPACK_IMAGE_HEIGHT():Int return 0x806E;

	public var MAX_3D_TEXTURE_SIZE(get, never):Int;

	private inline function get_MAX_3D_TEXTURE_SIZE():Int return 0x8073;

	public var MAX_ELEMENTS_VERTICES(get, never):Int;

	private inline function get_MAX_ELEMENTS_VERTICES():Int return 0x80E8;

	public var MAX_ELEMENTS_INDICES(get, never):Int;

	private inline function get_MAX_ELEMENTS_INDICES():Int return 0x80E9;

	public var MAX_TEXTURE_LOD_BIAS(get, never):Int;

	private inline function get_MAX_TEXTURE_LOD_BIAS():Int return 0x84FD;

	public var MAX_FRAGMENT_UNIFORM_COMPONENTS(get, never):Int;

	private inline function get_MAX_FRAGMENT_UNIFORM_COMPONENTS():Int return 0x8B49;

	public var MAX_VERTEX_UNIFORM_COMPONENTS(get, never):Int;

	private inline function get_MAX_VERTEX_UNIFORM_COMPONENTS():Int return 0x8B4A;

	public var MAX_ARRAY_TEXTURE_LAYERS(get, never):Int;

	private inline function get_MAX_ARRAY_TEXTURE_LAYERS():Int return 0x88FF;

	public var MIN_PROGRAM_TEXEL_OFFSET(get, never):Int;

	private inline function get_MIN_PROGRAM_TEXEL_OFFSET():Int return 0x8904;

	public var MAX_PROGRAM_TEXEL_OFFSET(get, never):Int;

	private inline function get_MAX_PROGRAM_TEXEL_OFFSET():Int return 0x8905;

	public var MAX_VARYING_COMPONENTS(get, never):Int;

	private inline function get_MAX_VARYING_COMPONENTS():Int return 0x8B4B;

	public var FRAGMENT_SHADER_DERIVATIVE_HINT(get, never):Int;

	private inline function get_FRAGMENT_SHADER_DERIVATIVE_HINT():Int return 0x8B8B;

	public var RASTERIZER_DISCARD(get, never):Int;

	private inline function get_RASTERIZER_DISCARD():Int return 0x8C89;

	public var VERTEX_ARRAY_BINDING(get, never):Int;

	private inline function get_VERTEX_ARRAY_BINDING():Int return 0x85B5;

	public var MAX_VERTEX_OUTPUT_COMPONENTS(get, never):Int;

	private inline function get_MAX_VERTEX_OUTPUT_COMPONENTS():Int return 0x9122;

	public var MAX_FRAGMENT_INPUT_COMPONENTS(get, never):Int;

	private inline function get_MAX_FRAGMENT_INPUT_COMPONENTS():Int return 0x9125;

	public var MAX_SERVER_WAIT_TIMEOUT(get, never):Int;

	private inline function get_MAX_SERVER_WAIT_TIMEOUT():Int return 0x9111;

	public var MAX_ELEMENT_INDEX(get, never):Int;

	private inline function get_MAX_ELEMENT_INDEX():Int return 0x8D6B;

	public var RED(get, never):Int;

	private inline function get_RED():Int return 0x1903;

	public var RGB8(get, never):Int;

	private inline function get_RGB8():Int return 0x8051;

	public var RGBA8(get, never):Int;

	private inline function get_RGBA8():Int return 0x8058;

	public var RGB10_A2(get, never):Int;

	private inline function get_RGB10_A2():Int return 0x8059;

	public var TEXTURE_3D(get, never):Int;

	private inline function get_TEXTURE_3D():Int return 0x806F;

	public var TEXTURE_WRAP_R(get, never):Int;

	private inline function get_TEXTURE_WRAP_R():Int return 0x8072;

	public var TEXTURE_MIN_LOD(get, never):Int;

	private inline function get_TEXTURE_MIN_LOD():Int return 0x813A;

	public var TEXTURE_MAX_LOD(get, never):Int;

	private inline function get_TEXTURE_MAX_LOD():Int return 0x813B;

	public var TEXTURE_BASE_LEVEL(get, never):Int;

	private inline function get_TEXTURE_BASE_LEVEL():Int return 0x813C;

	public var TEXTURE_MAX_LEVEL(get, never):Int;

	private inline function get_TEXTURE_MAX_LEVEL():Int return 0x813D;

	public var TEXTURE_COMPARE_MODE(get, never):Int;

	private inline function get_TEXTURE_COMPARE_MODE():Int return 0x884C;

	public var TEXTURE_COMPARE_FUNC(get, never):Int;

	private inline function get_TEXTURE_COMPARE_FUNC():Int return 0x884D;

	public var SRGB(get, never):Int;

	private inline function get_SRGB():Int return 0x8C40;

	public var SRGB8(get, never):Int;

	private inline function get_SRGB8():Int return 0x8C41;

	public var SRGB8_ALPHA8(get, never):Int;

	private inline function get_SRGB8_ALPHA8():Int return 0x8C43;

	public var COMPARE_REF_TO_TEXTURE(get, never):Int;

	private inline function get_COMPARE_REF_TO_TEXTURE():Int return 0x884E;

	public var RGBA32F(get, never):Int;

	private inline function get_RGBA32F():Int return 0x8814;

	public var RGB32F(get, never):Int;

	private inline function get_RGB32F():Int return 0x8815;

	public var RGBA16F(get, never):Int;

	private inline function get_RGBA16F():Int return 0x881A;

	public var RGB16F(get, never):Int;

	private inline function get_RGB16F():Int return 0x881B;

	public var TEXTURE_2D_ARRAY(get, never):Int;

	private inline function get_TEXTURE_2D_ARRAY():Int return 0x8C1A;

	public var TEXTURE_BINDING_2D_ARRAY(get, never):Int;

	private inline function get_TEXTURE_BINDING_2D_ARRAY():Int return 0x8C1D;

	public var R11F_G11F_B10F(get, never):Int;

	private inline function get_R11F_G11F_B10F():Int return 0x8C3A;

	public var RGB9_E5(get, never):Int;

	private inline function get_RGB9_E5():Int return 0x8C3D;

	public var RGBA32UI(get, never):Int;

	private inline function get_RGBA32UI():Int return 0x8D70;

	public var RGB32UI(get, never):Int;

	private inline function get_RGB32UI():Int return 0x8D71;

	public var RGBA16UI(get, never):Int;

	private inline function get_RGBA16UI():Int return 0x8D76;

	public var RGB16UI(get, never):Int;

	private inline function get_RGB16UI():Int return 0x8D77;

	public var RGBA8UI(get, never):Int;

	private inline function get_RGBA8UI():Int return 0x8D7C;

	public var RGB8UI(get, never):Int;

	private inline function get_RGB8UI():Int return 0x8D7D;

	public var RGBA32I(get, never):Int;

	private inline function get_RGBA32I():Int return 0x8D82;

	public var RGB32I(get, never):Int;

	private inline function get_RGB32I():Int return 0x8D83;

	public var RGBA16I(get, never):Int;

	private inline function get_RGBA16I():Int return 0x8D88;

	public var RGB16I(get, never):Int;

	private inline function get_RGB16I():Int return 0x8D89;

	public var RGBA8I(get, never):Int;

	private inline function get_RGBA8I():Int return 0x8D8E;

	public var RGB8I(get, never):Int;

	private inline function get_RGB8I():Int return 0x8D8F;

	public var RED_INTEGER(get, never):Int;

	private inline function get_RED_INTEGER():Int return 0x8D94;

	public var RGB_INTEGER(get, never):Int;

	private inline function get_RGB_INTEGER():Int return 0x8D98;

	public var RGBA_INTEGER(get, never):Int;

	private inline function get_RGBA_INTEGER():Int return 0x8D99;

	public var R8(get, never):Int;

	private inline function get_R8():Int return 0x8229;

	public var RG8(get, never):Int;

	private inline function get_RG8():Int return 0x822B;

	public var R16F(get, never):Int;

	private inline function get_R16F():Int return 0x822D;

	public var R32F(get, never):Int;

	private inline function get_R32F():Int return 0x822E;

	public var RG16F(get, never):Int;

	private inline function get_RG16F():Int return 0x822F;

	public var RG32F(get, never):Int;

	private inline function get_RG32F():Int return 0x8230;

	public var R8I(get, never):Int;

	private inline function get_R8I():Int return 0x8231;

	public var R8UI(get, never):Int;

	private inline function get_R8UI():Int return 0x8232;

	public var R16I(get, never):Int;

	private inline function get_R16I():Int return 0x8233;

	public var R16UI(get, never):Int;

	private inline function get_R16UI():Int return 0x8234;

	public var R32I(get, never):Int;

	private inline function get_R32I():Int return 0x8235;

	public var R32UI(get, never):Int;

	private inline function get_R32UI():Int return 0x8236;

	public var RG8I(get, never):Int;

	private inline function get_RG8I():Int return 0x8237;

	public var RG8UI(get, never):Int;

	private inline function get_RG8UI():Int return 0x8238;

	public var RG16I(get, never):Int;

	private inline function get_RG16I():Int return 0x8239;

	public var RG16UI(get, never):Int;

	private inline function get_RG16UI():Int return 0x823A;

	public var RG32I(get, never):Int;

	private inline function get_RG32I():Int return 0x823B;

	public var RG32UI(get, never):Int;

	private inline function get_RG32UI():Int return 0x823C;

	public var R8_SNORM(get, never):Int;

	private inline function get_R8_SNORM():Int return 0x8F94;

	public var RG8_SNORM(get, never):Int;

	private inline function get_RG8_SNORM():Int return 0x8F95;

	public var RGB8_SNORM(get, never):Int;

	private inline function get_RGB8_SNORM():Int return 0x8F96;

	public var RGBA8_SNORM(get, never):Int;

	private inline function get_RGBA8_SNORM():Int return 0x8F97;

	public var RGB10_A2UI(get, never):Int;

	private inline function get_RGB10_A2UI():Int return 0x906F;

	public var TEXTURE_IMMUTABLE_FORMAT(get, never):Int;

	private inline function get_TEXTURE_IMMUTABLE_FORMAT():Int return 0x912F;

	public var TEXTURE_IMMUTABLE_LEVELS(get, never):Int;

	private inline function get_TEXTURE_IMMUTABLE_LEVELS():Int return 0x82DF;

	public var UNSIGNED_INT_2_10_10_10_REV(get, never):Int;

	private inline function get_UNSIGNED_INT_2_10_10_10_REV():Int return 0x8368;

	public var UNSIGNED_INT_10F_11F_11F_REV(get, never):Int;

	private inline function get_UNSIGNED_INT_10F_11F_11F_REV():Int return 0x8C3B;

	public var UNSIGNED_INT_5_9_9_9_REV(get, never):Int;

	private inline function get_UNSIGNED_INT_5_9_9_9_REV():Int return 0x8C3E;

	public var FLOAT_32_UNSIGNED_INT_24_8_REV(get, never):Int;

	private inline function get_FLOAT_32_UNSIGNED_INT_24_8_REV():Int return 0x8DAD;

	public var UNSIGNED_INT_24_8(get, never):Int;

	private inline function get_UNSIGNED_INT_24_8():Int return 0x84FA;

	public var HALF_FLOAT(get, never):Int;

	private inline function get_HALF_FLOAT():Int return 0x140B;

	public var RG(get, never):Int;

	private inline function get_RG():Int return 0x8227;

	public var RG_INTEGER(get, never):Int;

	private inline function get_RG_INTEGER():Int return 0x8228;

	public var INT_2_10_10_10_REV(get, never):Int;

	private inline function get_INT_2_10_10_10_REV():Int return 0x8D9F;

	public var CURRENT_QUERY(get, never):Int;

	private inline function get_CURRENT_QUERY():Int return 0x8865;

	public var QUERY_RESULT(get, never):Int;

	private inline function get_QUERY_RESULT():Int return 0x8866;

	public var QUERY_RESULT_AVAILABLE(get, never):Int;

	private inline function get_QUERY_RESULT_AVAILABLE():Int return 0x8867;

	public var ANY_SAMPLES_PASSED(get, never):Int;

	private inline function get_ANY_SAMPLES_PASSED():Int return 0x8C2F;

	public var ANY_SAMPLES_PASSED_CONSERVATIVE(get, never):Int;

	private inline function get_ANY_SAMPLES_PASSED_CONSERVATIVE():Int return 0x8D6A;

	public var MAX_DRAW_BUFFERS(get, never):Int;

	private inline function get_MAX_DRAW_BUFFERS():Int return 0x8824;

	public var DRAW_BUFFER0(get, never):Int;

	private inline function get_DRAW_BUFFER0():Int return 0x8825;

	public var DRAW_BUFFER1(get, never):Int;

	private inline function get_DRAW_BUFFER1():Int return 0x8826;

	public var DRAW_BUFFER2(get, never):Int;

	private inline function get_DRAW_BUFFER2():Int return 0x8827;

	public var DRAW_BUFFER3(get, never):Int;

	private inline function get_DRAW_BUFFER3():Int return 0x8828;

	public var DRAW_BUFFER4(get, never):Int;

	private inline function get_DRAW_BUFFER4():Int return 0x8829;

	public var DRAW_BUFFER5(get, never):Int;

	private inline function get_DRAW_BUFFER5():Int return 0x882A;

	public var DRAW_BUFFER6(get, never):Int;

	private inline function get_DRAW_BUFFER6():Int return 0x882B;

	public var DRAW_BUFFER7(get, never):Int;

	private inline function get_DRAW_BUFFER7():Int return 0x882C;

	public var DRAW_BUFFER8(get, never):Int;

	private inline function get_DRAW_BUFFER8():Int return 0x882D;

	public var DRAW_BUFFER9(get, never):Int;

	private inline function get_DRAW_BUFFER9():Int return 0x882E;

	public var DRAW_BUFFER10(get, never):Int;

	private inline function get_DRAW_BUFFER10():Int return 0x882F;

	public var DRAW_BUFFER11(get, never):Int;

	private inline function get_DRAW_BUFFER11():Int return 0x8830;

	public var DRAW_BUFFER12(get, never):Int;

	private inline function get_DRAW_BUFFER12():Int return 0x8831;

	public var DRAW_BUFFER13(get, never):Int;

	private inline function get_DRAW_BUFFER13():Int return 0x8832;

	public var DRAW_BUFFER14(get, never):Int;

	private inline function get_DRAW_BUFFER14():Int return 0x8833;

	public var DRAW_BUFFER15(get, never):Int;

	private inline function get_DRAW_BUFFER15():Int return 0x8834;

	public var MAX_COLOR_ATTACHMENTS(get, never):Int;

	private inline function get_MAX_COLOR_ATTACHMENTS():Int return 0x8CDF;

	public var COLOR_ATTACHMENT1(get, never):Int;

	private inline function get_COLOR_ATTACHMENT1():Int return 0x8CE1;

	public var COLOR_ATTACHMENT2(get, never):Int;

	private inline function get_COLOR_ATTACHMENT2():Int return 0x8CE2;

	public var COLOR_ATTACHMENT3(get, never):Int;

	private inline function get_COLOR_ATTACHMENT3():Int return 0x8CE3;

	public var COLOR_ATTACHMENT4(get, never):Int;

	private inline function get_COLOR_ATTACHMENT4():Int return 0x8CE4;

	public var COLOR_ATTACHMENT5(get, never):Int;

	private inline function get_COLOR_ATTACHMENT5():Int return 0x8CE5;

	public var COLOR_ATTACHMENT6(get, never):Int;

	private inline function get_COLOR_ATTACHMENT6():Int return 0x8CE6;

	public var COLOR_ATTACHMENT7(get, never):Int;

	private inline function get_COLOR_ATTACHMENT7():Int return 0x8CE7;

	public var COLOR_ATTACHMENT8(get, never):Int;

	private inline function get_COLOR_ATTACHMENT8():Int return 0x8CE8;

	public var COLOR_ATTACHMENT9(get, never):Int;

	private inline function get_COLOR_ATTACHMENT9():Int return 0x8CE9;

	public var COLOR_ATTACHMENT10(get, never):Int;

	private inline function get_COLOR_ATTACHMENT10():Int return 0x8CEA;

	public var COLOR_ATTACHMENT11(get, never):Int;

	private inline function get_COLOR_ATTACHMENT11():Int return 0x8CEB;

	public var COLOR_ATTACHMENT12(get, never):Int;

	private inline function get_COLOR_ATTACHMENT12():Int return 0x8CEC;

	public var COLOR_ATTACHMENT13(get, never):Int;

	private inline function get_COLOR_ATTACHMENT13():Int return 0x8CED;

	public var COLOR_ATTACHMENT14(get, never):Int;

	private inline function get_COLOR_ATTACHMENT14():Int return 0x8CEE;

	public var COLOR_ATTACHMENT15(get, never):Int;

	private inline function get_COLOR_ATTACHMENT15():Int return 0x8CEF;

	public var SAMPLER_3D(get, never):Int;

	private inline function get_SAMPLER_3D():Int return 0x8B5F;

	public var SAMPLER_2D_SHADOW(get, never):Int;

	private inline function get_SAMPLER_2D_SHADOW():Int return 0x8B62;

	public var SAMPLER_2D_ARRAY(get, never):Int;

	private inline function get_SAMPLER_2D_ARRAY():Int return 0x8DC1;

	public var SAMPLER_2D_ARRAY_SHADOW(get, never):Int;

	private inline function get_SAMPLER_2D_ARRAY_SHADOW():Int return 0x8DC4;

	public var SAMPLER_CUBE_SHADOW(get, never):Int;

	private inline function get_SAMPLER_CUBE_SHADOW():Int return 0x8DC5;

	public var INT_SAMPLER_2D(get, never):Int;

	private inline function get_INT_SAMPLER_2D():Int return 0x8DCA;

	public var INT_SAMPLER_3D(get, never):Int;

	private inline function get_INT_SAMPLER_3D():Int return 0x8DCB;

	public var INT_SAMPLER_CUBE(get, never):Int;

	private inline function get_INT_SAMPLER_CUBE():Int return 0x8DCC;

	public var INT_SAMPLER_2D_ARRAY(get, never):Int;

	private inline function get_INT_SAMPLER_2D_ARRAY():Int return 0x8DCF;

	public var UNSIGNED_INT_SAMPLER_2D(get, never):Int;

	private inline function get_UNSIGNED_INT_SAMPLER_2D():Int return 0x8DD2;

	public var UNSIGNED_INT_SAMPLER_3D(get, never):Int;

	private inline function get_UNSIGNED_INT_SAMPLER_3D():Int return 0x8DD3;

	public var UNSIGNED_INT_SAMPLER_CUBE(get, never):Int;

	private inline function get_UNSIGNED_INT_SAMPLER_CUBE():Int return 0x8DD4;

	public var UNSIGNED_INT_SAMPLER_2D_ARRAY(get, never):Int;

	private inline function get_UNSIGNED_INT_SAMPLER_2D_ARRAY():Int return 0x8DD7;

	public var MAX_SAMPLES(get, never):Int;

	private inline function get_MAX_SAMPLES():Int return 0x8D57;

	public var SAMPLER_BINDING(get, never):Int;

	private inline function get_SAMPLER_BINDING():Int return 0x8919;

	public var PIXEL_PACK_BUFFER(get, never):Int;

	private inline function get_PIXEL_PACK_BUFFER():Int return 0x88EB;

	public var PIXEL_UNPACK_BUFFER(get, never):Int;

	private inline function get_PIXEL_UNPACK_BUFFER():Int return 0x88EC;

	public var PIXEL_PACK_BUFFER_BINDING(get, never):Int;

	private inline function get_PIXEL_PACK_BUFFER_BINDING():Int return 0x88ED;

	public var PIXEL_UNPACK_BUFFER_BINDING(get, never):Int;

	private inline function get_PIXEL_UNPACK_BUFFER_BINDING():Int return 0x88EF;

	public var COPY_READ_BUFFER(get, never):Int;

	private inline function get_COPY_READ_BUFFER():Int return 0x8F36;

	public var COPY_WRITE_BUFFER(get, never):Int;

	private inline function get_COPY_WRITE_BUFFER():Int return 0x8F37;

	public var COPY_READ_BUFFER_BINDING(get, never):Int;

	private inline function get_COPY_READ_BUFFER_BINDING():Int return 0x8F36;

	public var COPY_WRITE_BUFFER_BINDING(get, never):Int;

	private inline function get_COPY_WRITE_BUFFER_BINDING():Int return 0x8F37;

	public var UNSIGNED_INT_VEC2(get, never):Int;

	private inline function get_UNSIGNED_INT_VEC2():Int return 0x8DC6;

	public var UNSIGNED_INT_VEC3(get, never):Int;

	private inline function get_UNSIGNED_INT_VEC3():Int return 0x8DC7;

	public var UNSIGNED_INT_VEC4(get, never):Int;

	private inline function get_UNSIGNED_INT_VEC4():Int return 0x8DC8;

	public var UNSIGNED_NORMALIZED(get, never):Int;

	private inline function get_UNSIGNED_NORMALIZED():Int return 0x8C17;

	public var SIGNED_NORMALIZED(get, never):Int;

	private inline function get_SIGNED_NORMALIZED():Int return 0x8F9C;

	public var VERTEX_ATTRIB_ARRAY_INTEGER(get, never):Int;

	private inline function get_VERTEX_ATTRIB_ARRAY_INTEGER():Int return 0x88FD;

	public var VERTEX_ATTRIB_ARRAY_DIVISOR(get, never):Int;

	private inline function get_VERTEX_ATTRIB_ARRAY_DIVISOR():Int return 0x88FE;

	public var TRANSFORM_FEEDBACK_BUFFER_MODE(get, never):Int;

	private inline function get_TRANSFORM_FEEDBACK_BUFFER_MODE():Int return 0x8C7F;

	public var MAX_TRANSFORM_FEEDBACK_SEPARATE_COMPONENTS(get, never):Int;

	private inline function get_MAX_TRANSFORM_FEEDBACK_SEPARATE_COMPONENTS():Int return 0x8C80;

	public var TRANSFORM_FEEDBACK_VARYINGS(get, never):Int;

	private inline function get_TRANSFORM_FEEDBACK_VARYINGS():Int return 0x8C83;

	public var TRANSFORM_FEEDBACK_BUFFER_START(get, never):Int;

	private inline function get_TRANSFORM_FEEDBACK_BUFFER_START():Int return 0x8C84;

	public var TRANSFORM_FEEDBACK_BUFFER_SIZE(get, never):Int;

	private inline function get_TRANSFORM_FEEDBACK_BUFFER_SIZE():Int return 0x8C85;

	public var TRANSFORM_FEEDBACK_PRIMITIVES_WRITTEN(get, never):Int;

	private inline function get_TRANSFORM_FEEDBACK_PRIMITIVES_WRITTEN():Int return 0x8C88;

	public var MAX_TRANSFORM_FEEDBACK_INTERLEAVED_COMPONENTS(get, never):Int;

	private inline function get_MAX_TRANSFORM_FEEDBACK_INTERLEAVED_COMPONENTS():Int return 0x8C8A;

	public var MAX_TRANSFORM_FEEDBACK_SEPARATE_ATTRIBS(get, never):Int;

	private inline function get_MAX_TRANSFORM_FEEDBACK_SEPARATE_ATTRIBS():Int return 0x8C8B;

	public var INTERLEAVED_ATTRIBS(get, never):Int;

	private inline function get_INTERLEAVED_ATTRIBS():Int return 0x8C8C;

	public var SEPARATE_ATTRIBS(get, never):Int;

	private inline function get_SEPARATE_ATTRIBS():Int return 0x8C8D;

	public var TRANSFORM_FEEDBACK_BUFFER(get, never):Int;

	private inline function get_TRANSFORM_FEEDBACK_BUFFER():Int return 0x8C8E;

	public var TRANSFORM_FEEDBACK_BUFFER_BINDING(get, never):Int;

	private inline function get_TRANSFORM_FEEDBACK_BUFFER_BINDING():Int return 0x8C8F;

	public var TRANSFORM_FEEDBACK(get, never):Int;

	private inline function get_TRANSFORM_FEEDBACK():Int return 0x8E22;

	public var TRANSFORM_FEEDBACK_PAUSED(get, never):Int;

	private inline function get_TRANSFORM_FEEDBACK_PAUSED():Int return 0x8E23;

	public var TRANSFORM_FEEDBACK_ACTIVE(get, never):Int;

	private inline function get_TRANSFORM_FEEDBACK_ACTIVE():Int return 0x8E24;

	public var TRANSFORM_FEEDBACK_BINDING(get, never):Int;

	private inline function get_TRANSFORM_FEEDBACK_BINDING():Int return 0x8E25;

	public var FRAMEBUFFER_ATTACHMENT_COLOR_ENCODING(get, never):Int;

	private inline function get_FRAMEBUFFER_ATTACHMENT_COLOR_ENCODING():Int return 0x8210;

	public var FRAMEBUFFER_ATTACHMENT_COMPONENT_TYPE(get, never):Int;

	private inline function get_FRAMEBUFFER_ATTACHMENT_COMPONENT_TYPE():Int return 0x8211;

	public var FRAMEBUFFER_ATTACHMENT_RED_SIZE(get, never):Int;

	private inline function get_FRAMEBUFFER_ATTACHMENT_RED_SIZE():Int return 0x8212;

	public var FRAMEBUFFER_ATTACHMENT_GREEN_SIZE(get, never):Int;

	private inline function get_FRAMEBUFFER_ATTACHMENT_GREEN_SIZE():Int return 0x8213;

	public var FRAMEBUFFER_ATTACHMENT_BLUE_SIZE(get, never):Int;

	private inline function get_FRAMEBUFFER_ATTACHMENT_BLUE_SIZE():Int return 0x8214;

	public var FRAMEBUFFER_ATTACHMENT_ALPHA_SIZE(get, never):Int;

	private inline function get_FRAMEBUFFER_ATTACHMENT_ALPHA_SIZE():Int return 0x8215;

	public var FRAMEBUFFER_ATTACHMENT_DEPTH_SIZE(get, never):Int;

	private inline function get_FRAMEBUFFER_ATTACHMENT_DEPTH_SIZE():Int return 0x8216;

	public var FRAMEBUFFER_ATTACHMENT_STENCIL_SIZE(get, never):Int;

	private inline function get_FRAMEBUFFER_ATTACHMENT_STENCIL_SIZE():Int return 0x8217;

	public var FRAMEBUFFER_DEFAULT(get, never):Int;

	private inline function get_FRAMEBUFFER_DEFAULT():Int return 0x8218;

	public var DEPTH24_STENCIL8(get, never):Int;

	private inline function get_DEPTH24_STENCIL8():Int return 0x88F0;

	public var DRAW_FRAMEBUFFER_BINDING(get, never):Int;

	private inline function get_DRAW_FRAMEBUFFER_BINDING():Int return 0x8CA6;

	public var READ_FRAMEBUFFER(get, never):Int;

	private inline function get_READ_FRAMEBUFFER():Int return 0x8CA8;

	public var DRAW_FRAMEBUFFER(get, never):Int;

	private inline function get_DRAW_FRAMEBUFFER():Int return 0x8CA9;

	public var READ_FRAMEBUFFER_BINDING(get, never):Int;

	private inline function get_READ_FRAMEBUFFER_BINDING():Int return 0x8CAA;

	public var RENDERBUFFER_SAMPLES(get, never):Int;

	private inline function get_RENDERBUFFER_SAMPLES():Int return 0x8CAB;

	public var FRAMEBUFFER_ATTACHMENT_TEXTURE_LAYER(get, never):Int;

	private inline function get_FRAMEBUFFER_ATTACHMENT_TEXTURE_LAYER():Int return 0x8CD4;

	public var FRAMEBUFFER_INCOMPLETE_MULTISAMPLE(get, never):Int;

	private inline function get_FRAMEBUFFER_INCOMPLETE_MULTISAMPLE():Int return 0x8D56;

	public var UNIFORM_BUFFER(get, never):Int;

	private inline function get_UNIFORM_BUFFER():Int return 0x8A11;

	public var UNIFORM_BUFFER_BINDING(get, never):Int;

	private inline function get_UNIFORM_BUFFER_BINDING():Int return 0x8A28;

	public var UNIFORM_BUFFER_START(get, never):Int;

	private inline function get_UNIFORM_BUFFER_START():Int return 0x8A29;

	public var UNIFORM_BUFFER_SIZE(get, never):Int;

	private inline function get_UNIFORM_BUFFER_SIZE():Int return 0x8A2A;

	public var MAX_VERTEX_UNIFORM_BLOCKS(get, never):Int;

	private inline function get_MAX_VERTEX_UNIFORM_BLOCKS():Int return 0x8A2B;

	public var MAX_FRAGMENT_UNIFORM_BLOCKS(get, never):Int;

	private inline function get_MAX_FRAGMENT_UNIFORM_BLOCKS():Int return 0x8A2D;

	public var MAX_COMBINED_UNIFORM_BLOCKS(get, never):Int;

	private inline function get_MAX_COMBINED_UNIFORM_BLOCKS():Int return 0x8A2E;

	public var MAX_UNIFORM_BUFFER_BINDINGS(get, never):Int;

	private inline function get_MAX_UNIFORM_BUFFER_BINDINGS():Int return 0x8A2F;

	public var MAX_UNIFORM_BLOCK_SIZE(get, never):Int;

	private inline function get_MAX_UNIFORM_BLOCK_SIZE():Int return 0x8A30;

	public var MAX_COMBINED_VERTEX_UNIFORM_COMPONENTS(get, never):Int;

	private inline function get_MAX_COMBINED_VERTEX_UNIFORM_COMPONENTS():Int return 0x8A31;

	public var MAX_COMBINED_FRAGMENT_UNIFORM_COMPONENTS(get, never):Int;

	private inline function get_MAX_COMBINED_FRAGMENT_UNIFORM_COMPONENTS():Int return 0x8A33;

	public var UNIFORM_BUFFER_OFFSET_ALIGNMENT(get, never):Int;

	private inline function get_UNIFORM_BUFFER_OFFSET_ALIGNMENT():Int return 0x8A34;

	public var ACTIVE_UNIFORM_BLOCKS(get, never):Int;

	private inline function get_ACTIVE_UNIFORM_BLOCKS():Int return 0x8A36;

	public var UNIFORM_TYPE(get, never):Int;

	private inline function get_UNIFORM_TYPE():Int return 0x8A37;

	public var UNIFORM_SIZE(get, never):Int;

	private inline function get_UNIFORM_SIZE():Int return 0x8A38;

	public var UNIFORM_BLOCK_INDEX(get, never):Int;

	private inline function get_UNIFORM_BLOCK_INDEX():Int return 0x8A3A;

	public var UNIFORM_OFFSET(get, never):Int;

	private inline function get_UNIFORM_OFFSET():Int return 0x8A3B;

	public var UNIFORM_ARRAY_STRIDE(get, never):Int;

	private inline function get_UNIFORM_ARRAY_STRIDE():Int return 0x8A3C;

	public var UNIFORM_MATRIX_STRIDE(get, never):Int;

	private inline function get_UNIFORM_MATRIX_STRIDE():Int return 0x8A3D;

	public var UNIFORM_IS_ROW_MAJOR(get, never):Int;

	private inline function get_UNIFORM_IS_ROW_MAJOR():Int return 0x8A3E;

	public var UNIFORM_BLOCK_BINDING(get, never):Int;

	private inline function get_UNIFORM_BLOCK_BINDING():Int return 0x8A3F;

	public var UNIFORM_BLOCK_DATA_SIZE(get, never):Int;

	private inline function get_UNIFORM_BLOCK_DATA_SIZE():Int return 0x8A40;

	public var UNIFORM_BLOCK_ACTIVE_UNIFORMS(get, never):Int;

	private inline function get_UNIFORM_BLOCK_ACTIVE_UNIFORMS():Int return 0x8A42;

	public var UNIFORM_BLOCK_ACTIVE_UNIFORM_INDICES(get, never):Int;

	private inline function get_UNIFORM_BLOCK_ACTIVE_UNIFORM_INDICES():Int return 0x8A43;

	public var UNIFORM_BLOCK_REFERENCED_BY_VERTEX_SHADER(get, never):Int;

	private inline function get_UNIFORM_BLOCK_REFERENCED_BY_VERTEX_SHADER():Int return 0x8A44;

	public var UNIFORM_BLOCK_REFERENCED_BY_FRAGMENT_SHADER(get, never):Int;

	private inline function get_UNIFORM_BLOCK_REFERENCED_BY_FRAGMENT_SHADER():Int return 0x8A46;

	public var OBJECT_TYPE(get, never):Int;

	private inline function get_OBJECT_TYPE():Int return 0x9112;

	public var SYNC_CONDITION(get, never):Int;

	private inline function get_SYNC_CONDITION():Int return 0x9113;

	public var SYNC_STATUS(get, never):Int;

	private inline function get_SYNC_STATUS():Int return 0x9114;

	public var SYNC_FLAGS(get, never):Int;

	private inline function get_SYNC_FLAGS():Int return 0x9115;

	public var SYNC_FENCE(get, never):Int;

	private inline function get_SYNC_FENCE():Int return 0x9116;

	public var SYNC_GPU_COMMANDS_COMPLETE(get, never):Int;

	private inline function get_SYNC_GPU_COMMANDS_COMPLETE():Int return 0x9117;

	public var UNSIGNALED(get, never):Int;

	private inline function get_UNSIGNALED():Int return 0x9118;

	public var SIGNALED(get, never):Int;

	private inline function get_SIGNALED():Int return 0x9119;

	public var ALREADY_SIGNALED(get, never):Int;

	private inline function get_ALREADY_SIGNALED():Int return 0x911A;

	public var TIMEOUT_EXPIRED(get, never):Int;

	private inline function get_TIMEOUT_EXPIRED():Int return 0x911B;

	public var CONDITION_SATISFIED(get, never):Int;

	private inline function get_CONDITION_SATISFIED():Int return 0x911C;

	public var WAIT_FAILED(get, never):Int;

	private inline function get_WAIT_FAILED():Int return 0x911D;

	public var SYNC_FLUSH_COMMANDS_BIT(get, never):Int;

	private inline function get_SYNC_FLUSH_COMMANDS_BIT():Int return 0x00000001;

	public var COLOR(get, never):Int;

	private inline function get_COLOR():Int return 0x1800;

	public var DEPTH(get, never):Int;

	private inline function get_DEPTH():Int return 0x1801;

	public var STENCIL(get, never):Int;

	private inline function get_STENCIL():Int return 0x1802;

	public var MIN(get, never):Int;

	private inline function get_MIN():Int return 0x8007;

	public var MAX(get, never):Int;

	private inline function get_MAX():Int return 0x8008;

	public var DEPTH_COMPONENT24(get, never):Int;

	private inline function get_DEPTH_COMPONENT24():Int return 0x81A6;

	public var STREAM_READ(get, never):Int;

	private inline function get_STREAM_READ():Int return 0x88E1;

	public var STREAM_COPY(get, never):Int;

	private inline function get_STREAM_COPY():Int return 0x88E2;

	public var STATIC_READ(get, never):Int;

	private inline function get_STATIC_READ():Int return 0x88E5;

	public var STATIC_COPY(get, never):Int;

	private inline function get_STATIC_COPY():Int return 0x88E6;

	public var DYNAMIC_READ(get, never):Int;

	private inline function get_DYNAMIC_READ():Int return 0x88E9;

	public var DYNAMIC_COPY(get, never):Int;

	private inline function get_DYNAMIC_COPY():Int return 0x88EA;

	public var DEPTH_COMPONENT32F(get, never):Int;

	private inline function get_DEPTH_COMPONENT32F():Int return 0x8CAC;

	public var DEPTH32F_STENCIL8(get, never):Int;

	private inline function get_DEPTH32F_STENCIL8():Int return 0x8CAD;

	public var INVALID_INDEX(get, never):Int;

	private inline function get_INVALID_INDEX():Int return 0xFFFFFFFF;

	public var TIMEOUT_IGNORED(get, never):Int;

	private inline function get_TIMEOUT_IGNORED():Int return -1;

	public var MAX_CLIENT_WAIT_TIMEOUT_WEBGL(get, never):Int;

	private inline function get_MAX_CLIENT_WAIT_TIMEOUT_WEBGL():Int return 0x9247;

	/**
		The context made current through Lime's `lime_window_context_make_current`. As on Lime, where GL calls go to the
		current context, every window's GL then goes to it, until the application next renders a window
	**/
	@:noCompletion public static var selected:NativeGLCommands;

	private inline function commands():NativeGLCommands
	{
		final gl = selected != null && !selected.isClosed() ? selected : this;
		gl.makeCurrent();
		return gl;
	}

	/** The context GL calls go to, without making it current: a closed one answers no object as its own **/
	private inline function currentContext():NativeGLCommands
	{
		return selected != null && !selected.isClosed() ? selected : this;
	}

	// An object is named and deleted in the context that made it, whichever is current, as Lime defers a delete from
	// another context to the object's own
	private inline function ownerOf(object:lime._internal.flight.NativeGLObject):NativeGLCommands
	{
		return object != null ? @:privateAccess object.owner : commands();
	}

	private inline function objectName(type:NativeGLObjectType, object:GLObject):Int
	{
		final handle = GLObject.unwrap(object);
		// An object made from a raw GL name has no host handle; its name is used as it is
		return handle == null && object != null ? @:privateAccess object.id : ownerOf(handle).objectName(type, handle);
	}

	public inline function getInteger(pname:Int):Int
	{
		return commands().getInteger(pname);
	}

	public inline function getError():Int
	{
		return commands().getError();
	}

	public inline function clear(mask:Int):Void
	{
		commands().clear(mask);
	}

	public inline function clearColor(red:Float, green:Float, blue:Float, alpha:Float):Void
	{
		commands().clearColor(red, green, blue, alpha);
	}

	public inline function finish():Void
	{
		commands().finish();
	}

	public inline function hint(target:Int, mode:Int):Void
	{
		commands().hint(target, mode);
	}

	public inline function lineWidth(width:Float):Void
	{
		commands().lineWidth(width);
	}

	public inline function pixelStorei(pname:Int, param:Int):Void
	{
		commands().pixelStorei(pname, param);
	}

	public inline function texParameterf(target:Int, pname:Int, param:Float):Void
	{
		commands().texParameterf(target, pname, param);
	}

	public inline function getTexParameterf(target:Int, pname:Int):Float
	{
		return commands().getTexParameterf(target, pname);
	}

	public inline function getTexParameteri(target:Int, pname:Int):Int
	{
		return commands().getTexParameteri(target, pname);
	}

	public inline function flush():Void
	{
		commands().flush();
	}

	public inline function viewport(x:Int, y:Int, width:Int, height:Int):Void
	{
		commands().viewport(x, y, width, height);
	}

	public inline function scissor(x:Int, y:Int, width:Int, height:Int):Void
	{
		commands().scissor(x, y, width, height);
	}

	public inline function enable(cap:Int):Void
	{
		commands().enable(cap);
	}

	public inline function disable(cap:Int):Void
	{
		commands().disable(cap);
	}

	public inline function isEnabled(cap:Int):Bool
	{
		return commands().isEnabled(cap);
	}

	public inline function activeTexture(texture:Int):Void
	{
		commands().activeTexture(texture);
	}

	public inline function blendEquation(mode:Int):Void
	{
		commands().blendEquation(mode);
	}

	public inline function blendFunc(sfactor:Int, dfactor:Int):Void
	{
		commands().blendFunc(sfactor, dfactor);
	}

	public inline function blendColor(red:Float, green:Float, blue:Float, alpha:Float):Void
	{
		commands().blendColor(red, green, blue, alpha);
	}

	public inline function blendEquationSeparate(modeRGB:Int, modeAlpha:Int):Void
	{
		commands().blendEquationSeparate(modeRGB, modeAlpha);
	}

	public inline function blendFuncSeparate(srcRGB:Int, dstRGB:Int, srcAlpha:Int, dstAlpha:Int):Void
	{
		commands().blendFuncSeparate(srcRGB, dstRGB, srcAlpha, dstAlpha);
	}

	public inline function clearDepthf(depth:Float):Void
	{
		commands().clearDepth(depth);
	}

	public inline function depthRangef(zNear:Float, zFar:Float):Void
	{
		commands().depthRange(zNear, zFar);
	}

	public inline function clearDepth(depth:Float):Void
	{
		commands().clearDepth(depth);
	}

	public inline function clearStencil(s:Int):Void
	{
		commands().clearStencil(s);
	}

	public inline function colorMask(red:Bool, green:Bool, blue:Bool, alpha:Bool):Void
	{
		commands().colorMask(red, green, blue, alpha);
	}

	public inline function cullFace(mode:Int):Void
	{
		commands().cullFace(mode);
	}

	public inline function depthFunc(func:Int):Void
	{
		commands().depthFunc(func);
	}

	public inline function depthMask(flag:Bool):Void
	{
		commands().depthMask(flag);
	}

	public inline function disableVertexAttribArray(index:Int):Void
	{
		commands().disableVertexAttribArray(index);
	}

	public function vertexAttribPointer(index:Int, size:Int, type:Int, normalized:Bool, stride:Int, offset:DataPointer):Void
	{
		commands().vertexAttribPointer(index, size, type, normalized, stride, vertexBufferOffset(offset));
	}

	public function vertexAttribIPointer(index:Int, size:Int, type:Int, stride:Int, offset:DataPointer):Void
	{
		commands().vertexAttribIPointer(index, size, type, stride, vertexBufferOffset(offset));
	}

	// Lime 8.4: OpenGL 4.3 vertex attribute binding, and polygon mode on desktop OpenGL. Where the context lacks an
	// entry point the call does nothing, as Lime's does
	public function polygonMode(face:Int, mode:Int):Void
	{
		if (type == OPENGL) commands().polygonMode(face, mode);
	}

	public function pointSize(size:Float):Void
	{
		if (type == OPENGL) commands().pointSize(size);
	}

	public function copyImageSubData(srcName:GLTexture, srcTarget:Int, srcLevel:Int, srcX:Int, srcY:Int, srcZ:Int, dstName:GLTexture, dstTarget:Int,
			dstLevel:Int, dstX:Int, dstY:Int, dstZ:Int, srcWidth:Int, srcHeight:Int, srcDepth:Int):Void
	{
		commands().copyImageSubData([objectName(NativeGLObjectType.TEXTURE, srcName), srcTarget, srcLevel, srcX, srcY, srcZ,
			objectName(NativeGLObjectType.TEXTURE, dstName), dstTarget, dstLevel, dstX, dstY, dstZ, srcWidth, srcHeight, srcDepth]);
	}

	public function bindVertexBuffer(bindingindex:Int, buffer:GLBuffer, offset:DataPointer, stride:Int):Void
	{
		commands().bindVertexBuffer(bindingindex, objectName(NativeGLObjectType.BUFFER, buffer), (offset : Float), stride);
	}

	public function vertexAttribFormat(attribindex:Int, size:Int, type:Int, normalized:Bool, relativeoffset:Int):Void
	{
		commands().vertexAttribFormat(attribindex, size, type, normalized, relativeoffset);
	}

	public function vertexAttribIFormat(attribindex:Int, size:Int, type:Int, relativeoffset:Int):Void
	{
		commands().vertexAttribIFormat(attribindex, size, type, relativeoffset);
	}

	public function vertexAttribLFormat(attribindex:Int, size:Int, type:Int, relativeoffset:Int):Void
	{
		commands().vertexAttribLFormat(attribindex, size, type, relativeoffset);
	}

	public function vertexAttribBinding(attribindex:Int, bindingindex:Int):Void
	{
		commands().vertexAttribBinding(attribindex, bindingindex);
	}

	public function vertexBindingDivisor(bindingindex:Int, divisor:Int):Void
	{
		commands().vertexBindingDivisor(bindingindex, divisor);
	}

	/** As Lime's context: OPENGLES when the version string names OpenGL ES, and the version number in it **/
	public var type(get, never):RenderContextType;

	private function get_type():RenderContextType
	{
		final version:String = commands().getParameter(0x1F02);
		return version != null && version.indexOf("OpenGL ES") > -1 ? OPENGLES : OPENGL;
	}

	public var version(get, never):Float;

	private function get_version():Float
	{
		final version:String = commands().getParameter(0x1F02);
		final ereg = ~/[0-9]+[.]?[0-9]?/i;
		return version != null && ereg.match(version) ? Std.parseFloat(ereg.matched(0)) : 2;
	}

	public function vertexAttribDivisor(index:Int, divisor:Int):Void
	{
		commands().vertexAttribDivisor(index, divisor);
	}

	public function drawArrays(mode:Int, first:Int, count:Int):Void
	{
		commands().drawArrays(mode, first, count);
	}

	public function drawArraysInstanced(mode:Int, first:Int, count:Int, instanceCount:Int):Void
	{
		commands().drawArraysInstanced(mode, first, count, instanceCount);
	}

	public function drawElements(mode:Int, count:Int, type:Int, offset:DataPointer):Void
	{
		commands().drawElements(mode, count, type, vertexBufferOffset(offset));
	}

	public function drawElementsInstanced(mode:Int, count:Int, type:Int, offset:DataPointer, instanceCount:Int):Void
	{
		commands().drawElementsInstanced(mode, count, type, vertexBufferOffset(offset), instanceCount);
	}

	public function drawRangeElements(mode:Int, start:Int, end:Int, count:Int, type:Int, offset:DataPointer):Void
	{
		commands().drawRangeElements(mode, start, end, count, type, vertexBufferOffset(offset));
	}

	private static function vertexBufferOffset(pointer:DataPointer):Int
	{
		if (DataPointer.__hasBuffer(pointer)) throw new haxe.Exception("The active OpenGL context requires a bound buffer and a byte offset.");
		return DataPointer.__numberOf(pointer);
	}

	public inline function enableVertexAttribArray(index:Int):Void
	{
		commands().enableVertexAttribArray(index);
	}

	public inline function frontFace(mode:Int):Void
	{
		commands().frontFace(mode);
	}

	public inline function generateMipmap(target:Int):Void
	{
		commands().generateMipmap(target);
	}

	public inline function stencilFunc(func:Int, ref:Int, mask:Int):Void
	{
		commands().stencilFunc(func, ref, mask);
	}

	public inline function stencilMask(mask:Int):Void
	{
		commands().stencilMask(mask);
	}

	public inline function stencilFuncSeparate(face:Int, func:Int, ref:Int, mask:Int):Void
	{
		commands().stencilFuncSeparate(face, func, ref, mask);
	}

	public inline function stencilMaskSeparate(face:Int, mask:Int):Void
	{
		commands().stencilMaskSeparate(face, mask);
	}

	public inline function stencilOp(fail:Int, zfail:Int, zpass:Int):Void
	{
		commands().stencilOp(fail, zfail, zpass);
	}

	public inline function stencilOpSeparate(face:Int, fail:Int, zfail:Int, zpass:Int):Void
	{
		commands().stencilOpSeparate(face, fail, zfail, zpass);
	}

	public inline function texParameteri(target:Int, pname:Int, param:Int):Void
	{
		commands().texParameteri(target, pname, param);
	}

	public function getTexParameter(target:Int, pname:Int):Dynamic
	{
		return switch (pname)
		{
			case GL.TEXTURE_MAX_LOD, GL.TEXTURE_MIN_LOD:
				getTexParameterf(target, pname);
			case GL.TEXTURE_IMMUTABLE_FORMAT:
				getTexParameteri(target, pname) != 0;
			default:
				getTexParameteri(target, pname);
		};
	}

	public function getParameter(pname:Int):Dynamic
	{
		final gl = commands();
		return switch (pname)
		{
			case GL.ARRAY_BUFFER_BINDING, GL.ELEMENT_ARRAY_BUFFER_BINDING, GL.TRANSFORM_FEEDBACK_BUFFER_BINDING:
				GLObject.wrap(gl.rememberObject(NativeGLObjectType.BUFFER, gl.getInteger(pname)));
			case GL.FRAMEBUFFER_BINDING:
				GLObject.wrap(gl.rememberObject(NativeGLObjectType.FRAMEBUFFER, gl.getInteger(pname)));
			case GL.RENDERBUFFER_BINDING:
				GLObject.wrap(gl.rememberObject(NativeGLObjectType.RENDERBUFFER, gl.getInteger(pname)));
			case GL.TEXTURE_BINDING_2D, GL.TEXTURE_BINDING_CUBE_MAP:
				GLObject.wrap(gl.rememberObject(NativeGLObjectType.TEXTURE, gl.getInteger(pname)));
			case GL.TRANSFORM_FEEDBACK_BINDING:
				GLObject.wrap(gl.rememberObject(NativeGLObjectType.TRANSFORM_FEEDBACK, gl.getInteger(pname)));
			case GL.CURRENT_PROGRAM:
				GLObject.wrap(gl.rememberObject(NativeGLObjectType.PROGRAM, gl.getInteger(pname)));
			case GL.BLEND, GL.CULL_FACE, GL.DEPTH_TEST, GL.DEPTH_WRITEMASK, GL.DITHER, GL.POLYGON_OFFSET_FILL, GL.SAMPLE_COVERAGE_INVERT,
					GL.SCISSOR_TEST, GL.STENCIL_TEST, GL.UNPACK_FLIP_Y_WEBGL, GL.UNPACK_PREMULTIPLY_ALPHA_WEBGL:
				gl.getBoolean(pname);
			case GL.COLOR_WRITEMASK:
				final mask = haxe.io.Bytes.alloc(4);
				gl.getBooleanv(pname, mask, 0);
				[for (index in 0...4) mask.get(index) != 0];
			case GL.LINE_WIDTH, GL.POLYGON_OFFSET_FACTOR, GL.POLYGON_OFFSET_UNITS, GL.SAMPLE_COVERAGE_VALUE:
				gl.getFloat(pname);
			case GL.ALIASED_LINE_WIDTH_RANGE, GL.ALIASED_POINT_SIZE_RANGE, GL.COLOR_CLEAR_VALUE:
				final result = new Float32Array(pname == GL.COLOR_CLEAR_VALUE ? 4 : 2);
				final output:DataPointer = result;
				gl.getFloatv(pname, DataPointer.__bytesOf(output), DataPointer.__offsetOf(output));
				result;
			case GL.SCISSOR_BOX:
				final result = new Int32Array(4);
				final output:DataPointer = result;
				gl.getIntegerv(pname, DataPointer.__bytesOf(output), DataPointer.__offsetOf(output));
				result;
			case GL.COMPRESSED_TEXTURE_FORMATS:
				final result = new UInt32Array(gl.getInteger(GL.NUM_COMPRESSED_TEXTURE_FORMATS));
				final output:DataPointer = result;
				gl.getIntegerv(pname, DataPointer.__bytesOf(output), DataPointer.__offsetOf(output));
				result;
			case GL.MAX_VIEWPORT_DIMS, GL.VIEWPORT:
				new Int32Array((gl.getParameter(pname) : Array<Int>));
			case GL.BLEND_COLOR, GL.DEPTH_RANGE:
				new Float32Array((gl.getParameter(pname) : Array<Float>));
			default:
				gl.getParameter(pname);
		};
	}

	public function bindBuffer(target:Int, buffer:GLBuffer):Void
	{
		commands().bindBuffer(target, objectName(NativeGLObjectType.BUFFER, buffer));
	}

	public function bufferData(target:Int, size:Int, srcData:DataPointer, usage:Int):Void
	{
		commands().bufferDataRange(target, DataPointer.__bytesOf(srcData, size), usage, DataPointer.__offsetOf(srcData), size);
	}

	public function bufferSubData(target:Int, dstByteOffset:Int, size:Int, srcData:DataPointer):Void
	{
		commands().bufferSubDataRange(target, dstByteOffset, DataPointer.__bytesOf(srcData, size), DataPointer.__offsetOf(srcData), size);
	}

	public function getBufferSubData(target:Int, offset:DataPointer, size:Int, data:DataPointer):Void
	{
		if (DataPointer.__hasBuffer(offset)) throw new haxe.Exception("OpenGL buffer readback requires a byte offset.");
		commands().getBufferSubData(target, DataPointer.__numberOf(offset), DataPointer.__bytesOf(data, size), DataPointer.__offsetOf(data), size);
	}

	public function getBufferParameter(target:Int, pname:Int):Dynamic
	{
		return getBufferParameteri(target, pname);
	}

	public function getBufferParameteri(target:Int, pname:Int):Int
	{
		return commands().getBufferParameter(target, pname);
	}

	public inline function blitFramebuffer(srcX0:Int, srcY0:Int, srcX1:Int, srcY1:Int, dstX0:Int, dstY0:Int, dstX1:Int, dstY1:Int,
			mask:Int, filter:Int):Void
	{
		commands().blitFramebuffer(srcX0, srcY0, srcX1, srcY1, dstX0, dstY0, dstX1, dstY1, mask, filter);
	}

	public inline function readBuffer(src:Int):Void
	{
		commands().readBuffer(src);
	}

	public inline function clearBufferfi(buffer:Int, drawbuffer:Int, depth:Float, stencil:Int):Void
	{
		commands().clearBufferfi(buffer, drawbuffer, depth, stencil);
	}

	public inline function drawBuffers(buffers:Array<Int>):Void
	{
		commands().drawBuffers(buffers);
	}

	public inline function clearBufferfv(buffer:Int, drawbuffer:Int, value:DataPointer):Void
	{
		commands().clearBufferfv(buffer, drawbuffer, DataPointer.__bytesOf(value), DataPointer.__offsetOf(value));
	}

	public inline function clearBufferiv(buffer:Int, drawbuffer:Int, value:DataPointer):Void
	{
		commands().clearBufferiv(buffer, drawbuffer, DataPointer.__bytesOf(value), DataPointer.__offsetOf(value));
	}

	public inline function clearBufferuiv(buffer:Int, drawbuffer:Int, value:DataPointer):Void
	{
		commands().clearBufferuiv(buffer, drawbuffer, DataPointer.__bytesOf(value), DataPointer.__offsetOf(value));
	}

	public function bindFramebuffer(target:Int, framebuffer:GLFramebuffer):Void
	{
		commands().bindFramebuffer(target, objectName(NativeGLObjectType.FRAMEBUFFER, framebuffer));
	}

	public function bindRenderbuffer(target:Int, renderbuffer:GLRenderbuffer):Void
	{
		commands().bindRenderbuffer(target, objectName(NativeGLObjectType.RENDERBUFFER, renderbuffer));
	}

	public function bindTexture(target:Int, texture:GLTexture):Void
	{
		commands().bindTexture(target, objectName(NativeGLObjectType.TEXTURE, texture));
	}

	public function bindVertexArray(vertexArray:GLVertexArrayObject):Void
	{
		commands().bindVertexArray(objectName(NativeGLObjectType.VERTEX_ARRAY_OBJECT, vertexArray));
	}

	public function framebufferRenderbuffer(target:Int, attachment:Int, renderbuffertarget:Int, renderbuffer:GLRenderbuffer):Void
	{
		commands().framebufferRenderbuffer(target, attachment, renderbuffertarget, objectName(NativeGLObjectType.RENDERBUFFER, renderbuffer));
	}

	public inline function readPixels(x:Int, y:Int, width:Int, height:Int, format:Int, type:Int, data:DataPointer):Void
	{
		readPixelsView(x, y, width, height, format, type, data, null);
	}

	@:allow(lime.graphics.WebGL2RenderContext)
	private inline function readPixelsView(x:Int, y:Int, width:Int, height:Int, format:Int, type:Int, data:DataPointer, available:Null<Int>):Void
	{
		commands().readPixelsRange(x, y, width, height, format, type, DataPointer.__bytesOf(data), DataPointer.__offsetOf(data), available);
	}

	public inline function texImage2D(target:Int, level:Int, internalformat:Int, width:Int, height:Int, border:Int, format:Int,
			type:Int, data:DataPointer):Void
	{
		uploadTexImage2D(target, level, internalformat, width, height, border, format, type, data, null);
	}

	@:allow(lime.graphics.WebGL2RenderContext)
	@:allow(lime.graphics.opengl.GL)
	private inline function uploadTexImage2D(target:Int, level:Int, internalformat:Int, width:Int, height:Int, border:Int,
			format:Int, type:Int, data:DataPointer, available:Null<Int>):Void
	{
		commands().texImage2DRange(target, level, internalformat, width, height, border, format, type, DataPointer.__bytesOf(data), DataPointer.__offsetOf(data), available);
	}

	public inline function texImage3D(target:Int, level:Int, internalformat:Int, width:Int, height:Int, depth:Int, border:Int,
			format:Int, type:Int, data:DataPointer):Void
	{
		uploadTexImage3D(target, level, internalformat, width, height, depth, border, format, type, data, null);
	}

	@:allow(lime.graphics.WebGL2RenderContext)
	@:allow(lime.graphics.opengl.GL)
	private inline function uploadTexImage3D(target:Int, level:Int, internalformat:Int, width:Int, height:Int, depth:Int,
			border:Int, format:Int, type:Int, data:DataPointer, available:Null<Int>):Void
	{
		commands().texImage3DRange(target, level, internalformat, width, height, depth, border, format, type, DataPointer.__bytesOf(data), DataPointer.__offsetOf(data), available);
	}

	public inline function texSubImage2D(target:Int, level:Int, xoffset:Int, yoffset:Int, width:Int, height:Int, format:Int,
			type:Int, data:DataPointer):Void
	{
		uploadTexSubImage2D(target, level, xoffset, yoffset, width, height, format, type, data, null);
	}

	@:allow(lime.graphics.WebGL2RenderContext)
	@:allow(lime.graphics.opengl.GL)
	private inline function uploadTexSubImage2D(target:Int, level:Int, xoffset:Int, yoffset:Int, width:Int, height:Int,
			format:Int, type:Int, data:DataPointer, available:Null<Int>):Void
	{
		commands().texSubImage2DRange(target, level, xoffset, yoffset, width, height, format, type, DataPointer.__bytesOf(data), DataPointer.__offsetOf(data), available);
	}

	public inline function texSubImage3D(target:Int, level:Int, xoffset:Int, yoffset:Int, zoffset:Int, width:Int, height:Int,
			depth:Int, format:Int, type:Int, data:DataPointer):Void
	{
		uploadTexSubImage3D(target, level, xoffset, yoffset, zoffset, width, height, depth, format, type, data, null);
	}

	@:allow(lime.graphics.WebGL2RenderContext)
	@:allow(lime.graphics.opengl.GL)
	private inline function uploadTexSubImage3D(target:Int, level:Int, xoffset:Int, yoffset:Int, zoffset:Int, width:Int,
			height:Int, depth:Int, format:Int, type:Int, data:DataPointer, available:Null<Int>):Void
	{
		commands().texSubImage3DRange(target, level, xoffset, yoffset, zoffset, width, height, depth, format, type, DataPointer.__bytesOf(data), DataPointer.__offsetOf(data), available);
	}

	public inline function texStorage2D(target:Int, level:Int, internalformat:Int, width:Int, height:Int):Void
	{
		commands().texStorage2D(target, level, internalformat, width, height);
	}

	public inline function texStorage3D(target:Int, level:Int, internalformat:Int, width:Int, height:Int, depth:Int):Void
	{
		commands().texStorage3D(target, level, internalformat, width, height, depth);
	}

	public inline function copyTexImage2D(target:Int, level:Int, internalformat:Int, x:Int, y:Int, width:Int, height:Int, border:Int):Void
	{
		commands().copyTexImage2D(target, level, internalformat, x, y, width, height, border);
	}

	public inline function copyTexSubImage2D(target:Int, level:Int, xoffset:Int, yoffset:Int, x:Int, y:Int, width:Int, height:Int):Void
	{
		commands().copyTexSubImage2D(target, level, xoffset, yoffset, x, y, width, height);
	}

	public inline function copyTexSubImage3D(target:Int, level:Int, xoffset:Int, yoffset:Int, zoffset:Int, x:Int, y:Int, width:Int, height:Int):Void
	{
		commands().copyTexSubImage3D(target, level, xoffset, yoffset, zoffset, x, y, width, height);
	}

	public inline function framebufferTextureLayer(target:Int, attachment:Int, texture:GLTexture, level:Int, layer:Int):Void
	{
		commands().framebufferTextureLayer(target, attachment, objectName(NativeGLObjectType.TEXTURE, texture), level, layer);
	}

	public function getFramebufferAttachmentParameter(target:Int, attachment:Int, pname:Int):Dynamic
	{
		final gl = commands();
		final value = gl.getFramebufferAttachmentParameteri(target, attachment, pname);
		if (pname == GL.FRAMEBUFFER_ATTACHMENT_OBJECT_NAME && value != 0)
		{
			return switch (gl.getFramebufferAttachmentParameteri(target, attachment, GL.FRAMEBUFFER_ATTACHMENT_OBJECT_TYPE))
			{
				case GL.TEXTURE: (GLObject.wrap(gl.rememberObject(NativeGLObjectType.TEXTURE, value)) : GLTexture);
				case GL.RENDERBUFFER: (GLObject.wrap(gl.rememberObject(NativeGLObjectType.RENDERBUFFER, value)) : GLRenderbuffer);
				default: value;
			};
		}
		return value;
	}

	public inline function getFramebufferAttachmentParameteri(target:Int, attachment:Int, pname:Int):Int
	{
		return commands().getFramebufferAttachmentParameteri(target, attachment, pname);
	}

	public inline function getFramebufferAttachmentParameteriv(target:Int, attachment:Int, pname:Int, params:DataPointer):Void
	{
		commands().getFramebufferAttachmentParameteriv(target, attachment, pname, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public function getRenderbufferParameter(target:Int, pname:Int):Dynamic
	{
		return getRenderbufferParameteri(target, pname);
	}

	public inline function getRenderbufferParameteri(target:Int, pname:Int):Int
	{
		return commands().getRenderbufferParameteri(target, pname);
	}

	public inline function getRenderbufferParameteriv(target:Int, pname:Int, params:DataPointer):Void
	{
		commands().getRenderbufferParameteriv(target, pname, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public function framebufferTexture2D(target:Int, attachment:Int, textarget:Int, texture:GLTexture, level:Int):Void
	{
		commands().framebufferTexture2D(target, attachment, textarget, objectName(NativeGLObjectType.TEXTURE, texture), level);
	}

	public function checkFramebufferStatus(target:Int):Int
	{
		return commands().checkFramebufferStatus(target);
	}

	public function renderbufferStorage(target:Int, internalformat:Int, width:Int, height:Int):Void
	{
		commands().renderbufferStorage(target, internalformat, width, height);
	}

	public function renderbufferStorageMultisample(target:Int, samples:Int, internalformat:Int, width:Int, height:Int):Void
	{
		commands().renderbufferStorageMultisample(target, samples, internalformat, width, height);
	}

	public function shaderSource(shader:GLShader, source:String):Void
	{
		commands().shaderSource(objectName(NativeGLObjectType.SHADER, shader), source);
	}

	public function compileShader(shader:GLShader):Void
	{
		commands().compileShader(objectName(NativeGLObjectType.SHADER, shader));
	}

	private static function bufferOffset(value:DataPointer):Int
	{
		if (DataPointer.__hasBuffer(value)) throw new haxe.Exception("An OpenGL buffer offset must be numeric.");
		return DataPointer.__numberOf(value);
	}

	public inline function beginTransformFeedback(primitiveNode:Int):Void
	{
		commands().beginTransformFeedback(primitiveNode);
	}

	public inline function endTransformFeedback():Void
	{
		commands().endTransformFeedback();
	}

	public inline function pauseTransformFeedback():Void
	{
		commands().pauseTransformFeedback();
	}

	public inline function resumeTransformFeedback():Void
	{
		commands().resumeTransformFeedback();
	}

	public inline function createTransformFeedback():GLTransformFeedback
	{
		return GLObject.wrap(commands().createObject(NativeGLObjectType.TRANSFORM_FEEDBACK));
	}

	public inline function deleteTransformFeedback(transformFeedback:GLTransformFeedback):Void
	{
		ownerOf(GLObject.unwrap(transformFeedback)).deleteObject(NativeGLObjectType.TRANSFORM_FEEDBACK, GLObject.unwrap(transformFeedback));
	}

	public inline function isTransformFeedback(transformFeedback:GLTransformFeedback):Bool
	{
		return currentContext().isObjectHere(NativeGLObjectType.TRANSFORM_FEEDBACK, GLObject.unwrap(transformFeedback));
	}

	public inline function bindTransformFeedback(target:Int, transformFeedback:GLTransformFeedback):Void
	{
		commands().bindTransformFeedback(target, objectName(NativeGLObjectType.TRANSFORM_FEEDBACK, transformFeedback));
	}

	public inline function bindBufferBase(target:Int, index:Int, buffer:GLBuffer):Void
	{
		commands().bindBufferBase(target, index, objectName(NativeGLObjectType.BUFFER, buffer));
	}

	public inline function bindBufferRange(target:Int, index:Int, buffer:GLBuffer, offset:DataPointer, size:Int):Void
	{
		commands().bindBufferRange(target, index, objectName(NativeGLObjectType.BUFFER, buffer), bufferOffset(offset), size);
	}

	public inline function copyBufferSubData(readTarget:Int, writeTarget:Int, readOffset:DataPointer, writeOffset:DataPointer, size:Int):Void
	{
		commands().copyBufferSubData(readTarget, writeTarget, bufferOffset(readOffset), bufferOffset(writeOffset), size);
	}

	public inline function transformFeedbackVaryings(program:GLProgram, varyings:Array<String>, bufferMode:Int):Void
	{
		commands().transformFeedbackVaryings(objectName(NativeGLObjectType.PROGRAM, program), varyings, bufferMode);
	}

	public inline function vertexAttrib1f(index:Int, v0:Float):Void
	{
		commands().vertexAttrib1f(index, v0);
	}

	public inline function vertexAttrib1fv(index:Int, v:DataPointer):Void
	{
		commands().vertexAttrib1fv(index, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function vertexAttrib2f(index:Int, v0:Float, v1:Float):Void
	{
		commands().vertexAttrib2f(index, v0, v1);
	}

	public inline function vertexAttrib2fv(index:Int, v:DataPointer):Void
	{
		commands().vertexAttrib2fv(index, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function vertexAttrib3f(index:Int, v0:Float, v1:Float, v2:Float):Void
	{
		commands().vertexAttrib3f(index, v0, v1, v2);
	}

	public inline function vertexAttrib3fv(index:Int, v:DataPointer):Void
	{
		commands().vertexAttrib3fv(index, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function vertexAttrib4f(index:Int, v0:Float, v1:Float, v2:Float, v3:Float):Void
	{
		commands().vertexAttrib4f(index, v0, v1, v2, v3);
	}

	public inline function vertexAttrib4fv(index:Int, v:DataPointer):Void
	{
		commands().vertexAttrib4fv(index, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function vertexAttribI4i(index:Int, v0:Int, v1:Int, v2:Int, v3:Int):Void
	{
		commands().vertexAttribI4i(index, v0, v1, v2, v3);
	}

	public inline function vertexAttribI4iv(index:Int, v:DataPointer):Void
	{
		commands().vertexAttribI4iv(index, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function vertexAttribI4ui(index:Int, v0:Int, v1:Int, v2:Int, v3:Int):Void
	{
		commands().vertexAttribI4ui(index, v0, v1, v2, v3);
	}

	public inline function vertexAttribI4uiv(index:Int, v:DataPointer):Void
	{
		commands().vertexAttribI4uiv(index, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function getVertexAttribf(index:Int, pname:Int):Float
	{
		return commands().getVertexAttribf(index, pname);
	}

	public inline function getVertexAttribfv(index:Int, pname:Int, params:DataPointer):Void
	{
		commands().getVertexAttribfv(index, pname, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public inline function getVertexAttribi(index:Int, pname:Int):Int
	{
		return commands().getVertexAttribi(index, pname);
	}

	public inline function getVertexAttribiv(index:Int, pname:Int, params:DataPointer):Void
	{
		commands().getVertexAttribiv(index, pname, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public inline function getVertexAttribIi(index:Int, pname:Int):Int
	{
		return commands().getVertexAttribIi(index, pname);
	}

	public inline function getVertexAttribIiv(index:Int, pname:Int, params:DataPointer):Void
	{
		commands().getVertexAttribIiv(index, pname, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public inline function getVertexAttribIui(index:Int, pname:Int):Int
	{
		return commands().getVertexAttribIui(index, pname);
	}

	public inline function getVertexAttribIuiv(index:Int, pname:Int, params:DataPointer):Void
	{
		commands().getVertexAttribIuiv(index, pname, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public inline function getVertexAttrib(index:Int, pname:Int):Dynamic
	{
		return commands().getVertexAttribi(index, pname);
	}

	public inline function getVertexAttribPointerv(index:Int, pname:Int):DataPointer
	{
		return commands().getVertexAttribOffset(index, pname);
	}

	public inline function getTexParameterfv(target:Int, pname:Int, params:DataPointer):Void
	{
		commands().getTexParameterVector(target, pname, true, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public inline function getTexParameteriv(target:Int, pname:Int, params:DataPointer):Void
	{
		commands().getTexParameterVector(target, pname, false, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public inline function invalidateFramebuffer(target:Int, attachments:Array<Int>):Void
	{
		commands().invalidateFramebuffer(target, attachments);
	}

	public inline function invalidateSubFramebuffer(target:Int, attachments:Array<Int>, x:Int, y:Int, width:Int, height:Int):Void
	{
		commands().invalidateSubFramebuffer(target, attachments, x, y, width, height);
	}

	public inline function compressedTexImage2D(target:Int, level:Int, internalformat:Int, width:Int, height:Int, border:Int,
			imageSize:Int, data:DataPointer):Void
	{
		uploadCompressedTexImage2D(target, level, internalformat, width, height, border, imageSize, data, null);
	}

	@:allow(lime.graphics.WebGL2RenderContext)
	private inline function uploadCompressedTexImage2D(target:Int, level:Int, internalformat:Int, width:Int, height:Int,
			border:Int, imageSize:Int, data:DataPointer, available:Null<Int>):Void
	{
		commands().compressedTexImage2DRange(target, level, internalformat, width, height, border, imageSize, DataPointer.__bytesOf(data), DataPointer.__offsetOf(data), available);
	}

	public inline function compressedTexImage3D(target:Int, level:Int, internalformat:Int, width:Int, height:Int, depth:Int,
			border:Int, imageSize:Int, data:DataPointer):Void
	{
		uploadCompressedTexImage3D(target, level, internalformat, width, height, depth, border, imageSize, data, null);
	}

	@:allow(lime.graphics.WebGL2RenderContext)
	private inline function uploadCompressedTexImage3D(target:Int, level:Int, internalformat:Int, width:Int, height:Int,
			depth:Int, border:Int, imageSize:Int, data:DataPointer, available:Null<Int>):Void
	{
		commands().compressedTexImage3DRange(target, level, internalformat, width, height, depth, border, imageSize, DataPointer.__bytesOf(data), DataPointer.__offsetOf(data), available);
	}

	public inline function compressedTexSubImage2D(target:Int, level:Int, xoffset:Int, yoffset:Int, width:Int, height:Int,
			format:Int, imageSize:Int, data:DataPointer):Void
	{
		uploadCompressedTexSubImage2D(target, level, xoffset, yoffset, width, height, format, imageSize, data, null);
	}

	@:allow(lime.graphics.WebGL2RenderContext)
	private inline function uploadCompressedTexSubImage2D(target:Int, level:Int, xoffset:Int, yoffset:Int, width:Int, height:Int,
			format:Int, imageSize:Int, data:DataPointer, available:Null<Int>):Void
	{
		commands().compressedTexSubImage2DRange(target, level, xoffset, yoffset, width, height, format, imageSize, DataPointer.__bytesOf(data), DataPointer.__offsetOf(data), available);
	}

	public inline function compressedTexSubImage3D(target:Int, level:Int, xoffset:Int, yoffset:Int, zoffset:Int, width:Int,
			height:Int, depth:Int, format:Int, imageSize:Int, data:DataPointer):Void
	{
		uploadCompressedTexSubImage3D(target, level, xoffset, yoffset, zoffset, width, height, depth, format, imageSize, data, null);
	}

	@:allow(lime.graphics.WebGL2RenderContext)
	private inline function uploadCompressedTexSubImage3D(target:Int, level:Int, xoffset:Int, yoffset:Int, zoffset:Int, width:Int,
			height:Int, depth:Int, format:Int, imageSize:Int, data:DataPointer, available:Null<Int>):Void
	{
		commands().compressedTexSubImage3DRange(target, level, xoffset, yoffset, zoffset, width, height, depth, format, imageSize, DataPointer.__bytesOf(data), DataPointer.__offsetOf(data), available);
	}

	public inline function mapBufferRange(target:Int, offset:DataPointer, length:Int, access:Int):DataPointer
	{
		return mappedPointer(commands().mapBufferRange(target, vertexBufferOffset(offset), length, access));
	}

	public function unmapBuffer(target:Int):Bool
	{
		final bytes = commands().getBufferPointerv(target, 0x88BD); // BUFFER_MAP_POINTER
		if (bytes != null) mappedPointers.remove(bytes);
		return commands().unmapBuffer(target);
	}

	// A mapping is one pointer, as Lime's address is one number: mapBufferRange and getBufferPointerv give the same
	// DataPointer for it while it stays mapped
	private static final mappedPointers = new haxe.ds.ObjectMap<haxe.io.Bytes, DataPointer>();

	private static function mappedPointer(bytes:haxe.io.Bytes):DataPointer
	{
		if (bytes == null) return null;
		var pointer = mappedPointers.get(bytes);
		if (pointer == null) mappedPointers.set(bytes, pointer = (bytes : DataPointer));
		return pointer;
	}

	public inline function getBufferPointerv(target:Int, pname:Int):DataPointer
	{
		return mappedPointer(commands().getBufferPointerv(target, pname));
	}

	public inline function getBufferParameteriv(target:Int, pname:Int, params:DataPointer):Void
	{
		commands().getBufferParameteriv(target, pname, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public inline function getBufferParameteri64v(target:Int, pname:Int, params:DataPointer):Void
	{
		commands().getBufferParameteri64v(target, pname, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public inline function getProgramBinary(program:GLProgram, binaryFormat:Int):Bytes
	{
		return commands().getProgramBinary(objectName(NativeGLObjectType.PROGRAM, program), binaryFormat);
	}

	public inline function programBinary(program:GLProgram, binaryFormat:Int, binary:DataPointer, length:Int):Void
	{
		commands().programBinary(objectName(NativeGLObjectType.PROGRAM, program), binaryFormat, DataPointer.__bytesOf(binary), DataPointer.__offsetOf(binary), length);
	}

	public inline function programParameteri(program:GLProgram, pname:Int, value:Int):Void
	{
		commands().programParameteri(objectName(NativeGLObjectType.PROGRAM, program), pname, value);
	}

	public inline function shaderBinary(shaders:Array<GLShader>, binaryformat:Int, binary:DataPointer, length:Int):Void
	{
		commands().shaderBinary([for (shader in shaders) objectName(NativeGLObjectType.SHADER, shader)], binaryformat, DataPointer.__bytesOf(binary), DataPointer.__offsetOf(binary), length);
	}

	public inline function getUniformf(program:GLProgram, location:GLUniformLocation):Float
	{
		return commands().getUniformf(objectName(NativeGLObjectType.PROGRAM, program), location);
	}

	public inline function getUniformfv(program:GLProgram, location:GLUniformLocation, params:DataPointer):Void
	{
		commands().getUniformfv(objectName(NativeGLObjectType.PROGRAM, program), location, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public inline function getUniformi(program:GLProgram, location:GLUniformLocation):Int
	{
		return commands().getUniformi(objectName(NativeGLObjectType.PROGRAM, program), location);
	}

	public inline function getUniformiv(program:GLProgram, location:GLUniformLocation, params:DataPointer):Void
	{
		commands().getUniformiv(objectName(NativeGLObjectType.PROGRAM, program), location, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public inline function getUniformui(program:GLProgram, location:GLUniformLocation):Int
	{
		return commands().getUniformui(objectName(NativeGLObjectType.PROGRAM, program), location);
	}

	public inline function getUniformuiv(program:GLProgram, location:GLUniformLocation, params:DataPointer):Void
	{
		commands().getUniformuiv(objectName(NativeGLObjectType.PROGRAM, program), location, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public function getUniform(program:GLProgram, location:GLUniformLocation):Dynamic
	{
		final data = commands().getUniformValues(objectName(NativeGLObjectType.PROGRAM, program), location);
		if (data == null) return null;
		final values = data.values;
		final count = values.length >> 2;
		switch (data.kind)
		{
			case NativeGLUniformKind.FLOAT:
				if (count == 1) return values.getFloat(0);
				return new Float32Array(values);
			case NativeGLUniformKind.UNSIGNED:
				if (count == 1) return (values.getInt32(0) : UInt);
				return new UInt32Array(values);
			case NativeGLUniformKind.BOOLEAN:
				if (count == 1) return values.getInt32(0) != 0;
				return [for (index in 0...count) values.getInt32(index * 4) != 0];
			case NativeGLUniformKind.INTEGER:
				if (count == 1) return values.getInt32(0);
				return new Int32Array(values);
		}
	}

	public inline function getActiveUniformBlockName(program:GLProgram, uniformBlockIndex:Int):String
	{
		return commands().getActiveUniformBlockName(objectName(NativeGLObjectType.PROGRAM, program), uniformBlockIndex);
	}

	public inline function getActiveUniformBlocki(program:GLProgram, uniformBlockIndex:Int, pname:Int):Int
	{
		return commands().getActiveUniformBlocki(objectName(NativeGLObjectType.PROGRAM, program), uniformBlockIndex, pname);
	}

	public inline function getActiveUniformBlockiv(program:GLProgram, uniformBlockIndex:Int, pname:Int, params:DataPointer):Void
	{
		commands().getActiveUniformBlockiv(objectName(NativeGLObjectType.PROGRAM, program), uniformBlockIndex, pname, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public inline function getActiveUniformsiv(program:GLProgram, uniformIndices:Array<Int>, pname:Int, params:DataPointer):Void
	{
		commands().getActiveUniformsiv(objectName(NativeGLObjectType.PROGRAM, program), uniformIndices, pname, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public function getActiveUniforms(program:GLProgram, uniformIndices:Array<Int>, pname:Int):Dynamic
	{
		final values = commands().getActiveUniforms(objectName(NativeGLObjectType.PROGRAM, program), uniformIndices, pname);
		if (pname == GL.UNIFORM_IS_ROW_MAJOR) return [for (value in values) value != 0];
		return values;
	}

	public function getActiveUniformBlockParameter(program:GLProgram, uniformBlockIndex:Int, pname:Int):Dynamic
	{
		final backend = commands();
		final id = objectName(NativeGLObjectType.PROGRAM, program);
		if (pname == GL.UNIFORM_BLOCK_ACTIVE_UNIFORM_INDICES)
		{
			final values = new UInt32Array(backend.getActiveUniformBlocki(id, uniformBlockIndex, GL.UNIFORM_BLOCK_ACTIVE_UNIFORMS));
			final data:DataPointer = values;
			backend.getActiveUniformBlockiv(id, uniformBlockIndex, pname, DataPointer.__bytesOf(data), DataPointer.__offsetOf(data));
			return values;
		}
		final value = backend.getActiveUniformBlocki(id, uniformBlockIndex, pname);
		return switch (pname)
		{
			case GL.UNIFORM_BLOCK_REFERENCED_BY_VERTEX_SHADER, GL.UNIFORM_BLOCK_REFERENCED_BY_FRAGMENT_SHADER: value != 0;
			default: value;
		};
	}

	public inline function getUniformBlockIndex(program:GLProgram, uniformBlockName:String):Int
	{
		return commands().getUniformBlockIndex(objectName(NativeGLObjectType.PROGRAM, program), uniformBlockName);
	}

	public inline function getUniformIndices(program:GLProgram, uniformNames:Array<String>):Array<Int>
	{
		return commands().getUniformIndices(objectName(NativeGLObjectType.PROGRAM, program), uniformNames);
	}

	public inline function uniformBlockBinding(program:GLProgram, uniformBlockIndex:Int, uniformBlockBinding:Int):Void
	{
		commands().uniformBlockBinding(objectName(NativeGLObjectType.PROGRAM, program), uniformBlockIndex, uniformBlockBinding);
	}

	public inline function getBoolean(pname:Int):Bool
	{
		return commands().getBoolean(pname);
	}

	public inline function getBooleanv(pname:Int, params:DataPointer):Void
	{
		commands().getBooleanv(pname, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public inline function getFloat(pname:Int):Float
	{
		return commands().getFloat(pname);
	}

	public inline function getFloatv(pname:Int, params:DataPointer):Void
	{
		commands().getFloatv(pname, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public inline function getInteger64(pname:Int):Int64
	{
		return commands().getInteger64(pname);
	}

	public inline function getInteger64i(pname:Int):Int64
	{
		return commands().getIndexedInteger64(pname, 0);
	}

	public inline function getIntegerv(pname:Int, params:DataPointer):Void
	{
		commands().getIntegerv(pname, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public inline function getInteger64v(pname:Int, params:DataPointer):Void
	{
		commands().getInteger64v(pname, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public inline function getIntegeri_v(pname:Int, index:Int, params:DataPointer):Void
	{
		commands().getIntegeri_v(pname, index, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public inline function getInteger64i_v(pname:Int, index:Int, params:DataPointer):Void
	{
		commands().getInteger64i_v(pname, index, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public function getIndexedParameter(target:Int, index:Int):Dynamic
	{
		final backend = commands();
		return switch (target)
		{
			case GL.UNIFORM_BUFFER_BINDING, GL.TRANSFORM_FEEDBACK_BUFFER_BINDING:
				GLObject.wrap(backend.rememberObject(NativeGLObjectType.BUFFER, backend.getIndexedInteger(target, index)));
			case GL.UNIFORM_BUFFER_START, GL.UNIFORM_BUFFER_SIZE, GL.TRANSFORM_FEEDBACK_BUFFER_START, GL.TRANSFORM_FEEDBACK_BUFFER_SIZE:
				backend.getIndexedInteger64(target, index);
			default:
				null;
		};
	}

	public inline function getString(name:Int):String
	{
		return commands().getString(name);
	}

	public inline function getStringi(name:Int, index:Int):String
	{
		return commands().getStringi(name, index);
	}

	public inline function getFragDataLocation(program:GLProgram, name:String):Int
	{
		return commands().getFragDataLocation(objectName(NativeGLObjectType.PROGRAM, program), name);
	}

	public inline function getInternalformati(target:Int, internalformat:Int, pname:Int):Int
	{
		return commands().getInternalformati(target, internalformat, pname);
	}

	public inline function getInternalformativ(target:Int, internalformat:Int, pname:Int, bufSize:Int, params:DataPointer):Void
	{
		commands().getInternalformativ(target, internalformat, pname, bufSize, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public function getInternalformatParameter(target:Int, internalformat:Int, pname:Int):Dynamic
	{
		if (pname != GL.SAMPLES) return getInternalformati(target, internalformat, pname);
		final backend = commands();
		final count = backend.getInternalformati(target, internalformat, 0x9380); // NUM_SAMPLE_COUNTS
		final samples = new Int32Array(count);
		final pointer:DataPointer = samples;
		backend.getInternalformativ(target, internalformat, pname, count, DataPointer.__bytesOf(pointer), DataPointer.__offsetOf(pointer));
		return samples;
	}

	public inline function getTransformFeedbackVarying(program:GLProgram, index:Int):GLActiveInfo
	{
		return commands().getTransformFeedbackVarying(objectName(NativeGLObjectType.PROGRAM, program), index);
	}

	public inline function fenceSync(condition:Int, flags:Int):GLSync
	{
		return GLSync.wrap(commands().fenceSync(condition, flags));
	}

	public inline function deleteSync(sync:GLSync):Void
	{
		commands().deleteSync(sync.unwrap());
	}

	public inline function isSync(sync:GLSync):Bool
	{
		return commands().isSync(sync.unwrap());
	}

	public inline function clientWaitSync(sync:GLSync, flags:Int, timeout:Int64):Int
	{
		return commands().clientWaitSync(sync.unwrap(), flags, timeout);
	}

	public inline function waitSync(sync:GLSync, flags:Int, timeout:Int64):Void
	{
		commands().waitSync(sync.unwrap(), flags, timeout);
	}

	public inline function getSyncParameter(sync:GLSync, pname:Int):Dynamic
	{
		return commands().getSyncParameteri(sync.unwrap(), pname);
	}

	public inline function getSyncParameteri(sync:GLSync, pname:Int):Int
	{
		return commands().getSyncParameteri(sync.unwrap(), pname);
	}

	public inline function getSyncParameteriv(sync:GLSync, pname:Int, params:DataPointer):Void
	{
		commands().getSyncParameteriv(sync.unwrap(), pname, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public inline function getShaderSource(shader:GLShader):String
	{
		return commands().getShaderSource(objectName(NativeGLObjectType.SHADER, shader));
	}

	public inline function getShaderPrecisionFormat(shadertype:Int, precisiontype:Int):GLShaderPrecisionFormat
	{
		return commands().getShaderPrecisionFormat(shadertype, precisiontype);
	}

	public inline function getShaderiv(shader:GLShader, pname:Int, params:DataPointer):Void
	{
		commands().getShaderiv(objectName(NativeGLObjectType.SHADER, shader), pname, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public inline function getProgramiv(program:GLProgram, pname:Int, params:DataPointer):Void
	{
		commands().getProgramiv(objectName(NativeGLObjectType.PROGRAM, program), pname, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public inline function validateProgram(program:GLProgram):Void
	{
		commands().validateProgram(objectName(NativeGLObjectType.PROGRAM, program));
	}

	public inline function polygonOffset(factor:Float, units:Float):Void
	{
		commands().polygonOffset(factor, units);
	}

	public inline function sampleCoverage(value:Float, invert:Bool):Void
	{
		commands().sampleCoverage(value, invert);
	}

	public inline function releaseShaderCompiler():Void
	{
		commands().releaseShaderCompiler();
	}

	public function getShaderParameter(shader:GLShader, pname:Int):Dynamic
	{
		return getShaderi(shader, pname);
	}

	public function getShaderi(shader:GLShader, pname:Int):Int
	{
		return commands().getShaderParameter(objectName(NativeGLObjectType.SHADER, shader), pname);
	}

	public function getShaderInfoLog(shader:GLShader):String
	{
		return commands().getShaderInfoLog(objectName(NativeGLObjectType.SHADER, shader));
	}

	public function attachShader(program:GLProgram, shader:GLShader):Void
	{
		commands().attachShader(objectName(NativeGLObjectType.PROGRAM, program), objectName(NativeGLObjectType.SHADER, shader));
	}

	public function detachShader(program:GLProgram, shader:GLShader):Void
	{
		commands().detachShader(objectName(NativeGLObjectType.PROGRAM, program), objectName(NativeGLObjectType.SHADER, shader));
	}

	public function getAttachedShaders(program:GLProgram):Array<GLShader>
	{
		return [for (id in commands().getAttachedShaders(objectName(NativeGLObjectType.PROGRAM, program))) GLObject.wrap(this.rememberObject(NativeGLObjectType.SHADER, id))];
	}

	public function bindAttribLocation(program:GLProgram, index:Int, name:String):Void
	{
		commands().bindAttribLocation(objectName(NativeGLObjectType.PROGRAM, program), index, name);
	}

	public function linkProgram(program:GLProgram):Void
	{
		commands().linkProgram(objectName(NativeGLObjectType.PROGRAM, program));
	}

	public function useProgram(program:GLProgram):Void
	{
		commands().useProgram(objectName(NativeGLObjectType.PROGRAM, program));
	}

	public function getProgramParameter(program:GLProgram, pname:Int):Dynamic
	{
		return getProgrami(program, pname);
	}

	public function getProgrami(program:GLProgram, pname:Int):Int
	{
		return commands().getProgramParameter(objectName(NativeGLObjectType.PROGRAM, program), pname);
	}

	public function getProgramInfoLog(program:GLProgram):String
	{
		return commands().getProgramInfoLog(objectName(NativeGLObjectType.PROGRAM, program));
	}

	public function getAttribLocation(program:GLProgram, name:String):Int
	{
		return commands().getAttribLocation(objectName(NativeGLObjectType.PROGRAM, program), name);
	}

	public function getUniformLocation(program:GLProgram, name:String):GLUniformLocation
	{
		return commands().getUniformLocation(objectName(NativeGLObjectType.PROGRAM, program), name);
	}

	public function getActiveAttrib(program:GLProgram, index:Int):GLActiveInfo
	{
		return commands().getActiveAttrib(objectName(NativeGLObjectType.PROGRAM, program), index);
	}

	public function getActiveUniform(program:GLProgram, index:Int):GLActiveInfo
	{
		return commands().getActiveUniform(objectName(NativeGLObjectType.PROGRAM, program), index);
	}

	public function uniform1i(location:GLUniformLocation, x:Int):Void
	{
		commands().uniform1i(location, x);
	}

	public function uniform4f(location:GLUniformLocation, x:Float, y:Float, z:Float, w:Float):Void
	{
		commands().uniform4f(location, x, y, z, w);
	}

	public function uniform1f(location:GLUniformLocation, v0:Float):Void
	{
		commands().uniform1f(location, v0);
	}

	public function uniform2f(location:GLUniformLocation, v0:Float, v1:Float):Void
	{
		commands().uniform2f(location, v0, v1);
	}

	public function uniform3f(location:GLUniformLocation, v0:Float, v1:Float, v2:Float):Void
	{
		commands().uniform3f(location, v0, v1, v2);
	}

	public function uniform2i(location:GLUniformLocation, x:Int, y:Int):Void
	{
		commands().uniform2i(location, x, y);
	}

	public function uniform3i(location:GLUniformLocation, v0:Int, v1:Int, v2:Int):Void
	{
		commands().uniform3i(location, v0, v1, v2);
	}

	public function uniform4i(location:GLUniformLocation, v0:Int, v1:Int, v2:Int, v3:Int):Void
	{
		commands().uniform4i(location, v0, v1, v2, v3);
	}

	public function uniform1ui(location:GLUniformLocation, v0:Int):Void
	{
		commands().uniform1ui(location, v0);
	}

	public function uniform2ui(location:GLUniformLocation, x:Int, y:Int):Void
	{
		commands().uniform2ui(location, x, y);
	}

	public function uniform3ui(location:GLUniformLocation, v0:Int, v1:Int, v2:Int):Void
	{
		commands().uniform3ui(location, v0, v1, v2);
	}

	public function uniform4ui(location:GLUniformLocation, v0:Int, v1:Int, v2:Int, v3:Int):Void
	{
		commands().uniform4ui(location, v0, v1, v2, v3);
	}

	public inline function uniform1fv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform1fv(location, count, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function uniform1iv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform1iv(location, count, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function uniform1uiv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform1uiv(location, count, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function uniform2fv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform2fv(location, count, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function uniform2iv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform2iv(location, count, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function uniform2uiv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform2uiv(location, count, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function uniform3fv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform3fv(location, count, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function uniform3iv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform3iv(location, count, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function uniform3uiv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform3uiv(location, count, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function uniform4fv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform4fvRange(location, count, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function uniform4iv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform4iv(location, count, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function uniform4uiv(location:GLUniformLocation, count:Int, v:DataPointer):Void
	{
		commands().uniform4uiv(location, count, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function uniformMatrix2fv(location:GLUniformLocation, count:Int, transpose:Bool, v:DataPointer):Void
	{
		commands().uniformMatrix2fv(location, count, transpose, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function uniformMatrix2x3fv(location:GLUniformLocation, count:Int, transpose:Bool, v:DataPointer):Void
	{
		commands().uniformMatrix2x3fv(location, count, transpose, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function uniformMatrix2x4fv(location:GLUniformLocation, count:Int, transpose:Bool, v:DataPointer):Void
	{
		commands().uniformMatrix2x4fv(location, count, transpose, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function uniformMatrix3fv(location:GLUniformLocation, count:Int, transpose:Bool, v:DataPointer):Void
	{
		commands().uniformMatrix3fv(location, count, transpose, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function uniformMatrix3x2fv(location:GLUniformLocation, count:Int, transpose:Bool, v:DataPointer):Void
	{
		commands().uniformMatrix3x2fv(location, count, transpose, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function uniformMatrix3x4fv(location:GLUniformLocation, count:Int, transpose:Bool, v:DataPointer):Void
	{
		commands().uniformMatrix3x4fv(location, count, transpose, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function uniformMatrix4fv(location:GLUniformLocation, count:Int, transpose:Bool, v:DataPointer):Void
	{
		commands().uniformMatrix4fvRange(location, count, transpose, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function uniformMatrix4x2fv(location:GLUniformLocation, count:Int, transpose:Bool, v:DataPointer):Void
	{
		commands().uniformMatrix4x2fv(location, count, transpose, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public inline function uniformMatrix4x3fv(location:GLUniformLocation, count:Int, transpose:Bool, v:DataPointer):Void
	{
		commands().uniformMatrix4x3fv(location, count, transpose, DataPointer.__bytesOf(v), DataPointer.__offsetOf(v));
	}

	public function getContextAttributes():GLContextAttributes
	{
		return this.isClosed() ? null : this.getContextAttributes();
	}

	public inline function isContextLost():Bool
	{
		return this.isClosed();
	}

	public function getSupportedExtensions():Array<String>
	{
		return commands().getSupportedExtensions();
	}

	public function createBuffer():GLBuffer
	{
		return GLObject.wrap(commands().createObject(NativeGLObjectType.BUFFER));
	}

	public function createFramebuffer():GLFramebuffer
	{
		return GLObject.wrap(commands().createObject(NativeGLObjectType.FRAMEBUFFER));
	}

	public function createProgram():GLProgram
	{
		return GLObject.wrap(commands().createObject(NativeGLObjectType.PROGRAM));
	}

	public function createRenderbuffer():GLRenderbuffer
	{
		return GLObject.wrap(commands().createObject(NativeGLObjectType.RENDERBUFFER));
	}

	public function createShader(type:Int):GLShader
	{
		return GLObject.wrap(commands().createObject(NativeGLObjectType.SHADER, type));
	}

	public function createTexture():GLTexture
	{
		return GLObject.wrap(commands().createObject(NativeGLObjectType.TEXTURE));
	}

	public function createVertexArray():GLVertexArrayObject
	{
		return GLObject.wrap(commands().createObject(NativeGLObjectType.VERTEX_ARRAY_OBJECT));
	}

	public function deleteBuffer(buffer:GLBuffer):Void
	{
		ownerOf(GLObject.unwrap(buffer)).deleteObject(NativeGLObjectType.BUFFER, GLObject.unwrap(buffer));
	}

	public function deleteFramebuffer(framebuffer:GLFramebuffer):Void
	{
		ownerOf(GLObject.unwrap(framebuffer)).deleteObject(NativeGLObjectType.FRAMEBUFFER, GLObject.unwrap(framebuffer));
	}

	public function deleteProgram(program:GLProgram):Void
	{
		ownerOf(GLObject.unwrap(program)).deleteObject(NativeGLObjectType.PROGRAM, GLObject.unwrap(program));
	}

	public function deleteRenderbuffer(renderbuffer:GLRenderbuffer):Void
	{
		ownerOf(GLObject.unwrap(renderbuffer)).deleteObject(NativeGLObjectType.RENDERBUFFER, GLObject.unwrap(renderbuffer));
	}

	public function deleteShader(shader:GLShader):Void
	{
		ownerOf(GLObject.unwrap(shader)).deleteObject(NativeGLObjectType.SHADER, GLObject.unwrap(shader));
	}

	public function deleteTexture(texture:GLTexture):Void
	{
		ownerOf(GLObject.unwrap(texture)).deleteObject(NativeGLObjectType.TEXTURE, GLObject.unwrap(texture));
	}

	public function deleteVertexArray(vertexArray:GLVertexArrayObject):Void
	{
		ownerOf(GLObject.unwrap(vertexArray)).deleteObject(NativeGLObjectType.VERTEX_ARRAY_OBJECT, GLObject.unwrap(vertexArray));
	}

	public function isBuffer(buffer:GLBuffer):Bool
	{
		return currentContext().isObjectHere(NativeGLObjectType.BUFFER, GLObject.unwrap(buffer));
	}

	public function isFramebuffer(framebuffer:GLFramebuffer):Bool
	{
		return currentContext().isObjectHere(NativeGLObjectType.FRAMEBUFFER, GLObject.unwrap(framebuffer));
	}

	public function isProgram(program:GLProgram):Bool
	{
		return currentContext().isObjectHere(NativeGLObjectType.PROGRAM, GLObject.unwrap(program));
	}

	public function isRenderbuffer(renderbuffer:GLRenderbuffer):Bool
	{
		return currentContext().isObjectHere(NativeGLObjectType.RENDERBUFFER, GLObject.unwrap(renderbuffer));
	}

	public function isShader(shader:GLShader):Bool
	{
		return currentContext().isObjectHere(NativeGLObjectType.SHADER, GLObject.unwrap(shader));
	}

	public function isTexture(texture:GLTexture):Bool
	{
		return currentContext().isObjectHere(NativeGLObjectType.TEXTURE, GLObject.unwrap(texture));
	}

	public function isVertexArray(vertexArray:GLVertexArrayObject):Bool
	{
		return currentContext().isObjectHere(NativeGLObjectType.VERTEX_ARRAY_OBJECT, GLObject.unwrap(vertexArray));
	}

	public inline function createQuery():GLQuery
	{
		return GLObject.wrap(commands().createObject(NativeGLObjectType.QUERY));
	}

	public inline function deleteQuery(query:GLQuery):Void
	{
		ownerOf(GLObject.unwrap(query)).deleteObject(NativeGLObjectType.QUERY, GLObject.unwrap(query));
	}

	public inline function isQuery(query:GLQuery):Bool
	{
		return currentContext().isObjectHere(NativeGLObjectType.QUERY, GLObject.unwrap(query));
	}

	public inline function beginQuery(target:Int, query:GLQuery):Void
	{
		commands().beginQuery(target, GLObject.unwrap(query));
	}

	public inline function endQuery(target:Int):Void
	{
		commands().endQuery(target);
	}

	public inline function getQuery(target:Int, pname:Int):GLQuery
	{
		final gl = commands();
		return GLObject.wrap(gl.rememberObject(NativeGLObjectType.QUERY, gl.getQueryi(target, pname)));
	}

	public function getQueryParameter(query:GLQuery, pname:Int):Dynamic
	{
		// What WebGL 2 gives, built on the typed getter, as in Lime 8.4 (#2677)
		if (query == null) return null;
		final value = getQueryObjectui(query, pname);
		return pname == 0x8867 /* QUERY_RESULT_AVAILABLE */ ? value != 0 : value;
	}

	public inline function getQueryi(target:Int, pname:Int):Int
	{
		return commands().getQueryi(target, pname);
	}

	public inline function getQueryiv(target:Int, pname:Int, params:DataPointer):Void
	{
		commands().getQueryiv(target, pname, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public inline function getQueryObjectui(query:GLQuery, pname:Int):Int
	{
		return commands().getQueryObjectui(GLObject.unwrap(query), pname);
	}

	public inline function getQueryObjectuiv(query:GLQuery, pname:Int, params:DataPointer):Void
	{
		commands().getQueryObjectuiv(GLObject.unwrap(query), pname, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params));
	}

	public inline function createSampler():GLSampler
	{
		return GLObject.wrap(commands().createObject(NativeGLObjectType.SAMPLER));
	}

	public inline function deleteSampler(sampler:GLSampler):Void
	{
		ownerOf(GLObject.unwrap(sampler)).deleteObject(NativeGLObjectType.SAMPLER, GLObject.unwrap(sampler));
	}

	public inline function isSampler(sampler:GLSampler):Bool
	{
		return currentContext().isObjectHere(NativeGLObjectType.SAMPLER, GLObject.unwrap(sampler));
	}

	public inline function bindSampler(unit:Int, sampler:GLSampler):Void
	{
		final gl = commands();
		gl.bindSampler(unit, gl.objectName(NativeGLObjectType.SAMPLER, GLObject.unwrap(sampler)));
	}

	public inline function samplerParameterf(sampler:GLSampler, pname:Int, param:Float):Void
	{
		final gl = commands();
		gl.samplerParameterf(gl.objectName(NativeGLObjectType.SAMPLER, GLObject.unwrap(sampler)), pname, param);
	}

	public inline function samplerParameteri(sampler:GLSampler, pname:Int, param:Int):Void
	{
		final gl = commands();
		gl.samplerParameteri(gl.objectName(NativeGLObjectType.SAMPLER, GLObject.unwrap(sampler)), pname, param);
	}

	public inline function getSamplerParameter(sampler:GLSampler, pname:Int):Dynamic
	{
		// Lime 8.3.2 reserves native sampler queries for the typed methods.
		return null;
	}

	public inline function getSamplerParameterf(sampler:GLSampler, pname:Int):Float
	{
		final gl = commands();
		return gl.getSamplerParameterf(gl.objectName(NativeGLObjectType.SAMPLER, GLObject.unwrap(sampler)), pname);
	}

	public inline function getSamplerParameteri(sampler:GLSampler, pname:Int):Int
	{
		final gl = commands();
		return gl.getSamplerParameteri(gl.objectName(NativeGLObjectType.SAMPLER, GLObject.unwrap(sampler)), pname);
	}

	public inline function getSamplerParameterfv(sampler:GLSampler, pname:Int, params:DataPointer):Void
	{
		final gl = commands();
		gl.getSamplerParameterVector(gl.objectName(NativeGLObjectType.SAMPLER, GLObject.unwrap(sampler)), pname, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params), true);
	}

	public inline function getSamplerParameteriv(sampler:GLSampler, pname:Int, params:DataPointer):Void
	{
		final gl = commands();
		gl.getSamplerParameterVector(gl.objectName(NativeGLObjectType.SAMPLER, GLObject.unwrap(sampler)), pname, DataPointer.__bytesOf(params), DataPointer.__offsetOf(params), false);
	}

	public function getExtension(name:String):Dynamic
	{
		final gl = commands();
		if (name == "EXT_bgra" && hasCoreBGRA(gl))
		{
			var extension = bgraExtensions.get(gl);
			if (extension == null) bgraExtensions.set(gl, extension = @:privateAccess new lime.graphics.opengl.ext.EXT_bgra());
			return extension;
		}
		return gl.getExtensionObject(name, () -> NativeGLExtensions.create(name, (this : OpenGLRenderContext)) ?? gl.getExtension(name));
	}

	// BGRA pixel data is core in desktop OpenGL from 1.2. Flight's core-profile context no longer lists GL_EXT_bgra,
	// which the compatibility context Lime makes does, and stock OpenFL uploads its BGRA bitmaps only where it is found
	private static final bgraExtensions = new haxe.ds.ObjectMap<NativeGLCommands, Dynamic>();

	private static function hasCoreBGRA(gl:NativeGLCommands):Bool
	{
		final version:String = gl.getParameter(0x1F02); // VERSION
		return version != null && !StringTools.startsWith(version, "OpenGL ES");
	}
}
#end
