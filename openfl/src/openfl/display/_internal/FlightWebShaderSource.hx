package openfl.display._internal;

#if (openfl_flight_web || openfl_flight_native_host)
/** Adapts the fragment-stage GLSL used by the OpenFL display APIs. **/
@:noCompletion
class FlightWebShaderSource
{
	public static function renderEventSource(source:String, fragment:Bool, desktop:Bool = false):String
	{
		if (~/^\s*#version\s+300\s+es\b/.match(source)) return desktop ? StringTools.ltrim(source) : source;
		if (desktop && ~/^\s*#version\s+[34]\d\d\s+core\b/.match(source)) return StringTools.ltrim(source);
		source = ~/^\s*#version[^\r\n]*[\r\n]+/.replace(source, "");
		source = ~/\bvarying\b/g.replace(source, fragment ? "in" : "out");
		source = ~/\battribute\b/g.replace(source, "in");
		source = ~/\btexture2D\b/g.replace(source, "texture");
		source = ~/\bgl_FragColor\b/g.replace(source, "openfl_fragmentColor");
		return "#version 300 es\nprecision highp float;\n" + (fragment ? "out vec4 openfl_fragmentColor;\n" : "") + source;
	}

	public static function filterFragment(source:String, samplerMacro:Bool = false):String
	{
		final webGl2 = ~/^\s*#version\s+300\s+es\b/;
		if (webGl2.match(source)) return source;
		// Flight's render targets use a bottom-origin UV. OpenFL's shader sees top-origin UV.
		return convert(source, "in vec2 v_texCoord;",
			"openfl_TextureCoordv = vec2(v_texCoord.x, 1.0 - v_texCoord.y);", true, false, samplerMacro);
	}

	#if openfl_flight_native_host
	public static function desktopFilterFragment(source:String):String
	{
		var fragment = filterFragment(source);
		final input = ~/\bin\s+(?:(?:lowp|mediump|highp)\s+)?vec2\s+v_texCoord\s*;/;
		if (!input.match(fragment))
		{
			final version = ~/^\s*#version[^\r\n]*[\r\n]+/;
			fragment = version.map(fragment, match -> match.matched(0) + "in highp vec2 v_texCoord;\n");
		}
		final main = ~/\bvoid\s+main\s*\(\s*(?:void\s*)?\)\s*\{/;
		// Flight binds a vertex UV for every fullscreen pass, including constant shaders.
		return main.map(fragment, match -> match.matched(0) + " if (v_texCoord.x < -1.0) discard; ");
	}
	#end

	public static function paintFragment(source:String):String
	{
		return convert(source, "in vec2 v_texCoord;\nuniform vec4 u_color;", "openfl_TextureCoordv = v_texCoord;", false);
	}

	public static function tileFragment(source:String):String
	{
		return convert(source, "in vec2 v_texCoord;\nuniform vec4 u_color;", "openfl_TextureCoordv = v_texCoord;", false, true);
	}

	// OpenFL's html5 Shader prefixes both stages with `precision mediump float;` (lowp for ShaderPrecision.FAST),
	// not highp. Drivers that run mediump at 16 bits (Mesa) then round texture coordinates as stock does, so a custom
	// shader's sampling follows the stock texels. Native targets keep highp, as stock picks it there.
	public static function webPrecision(shader:openfl.display.Shader):String
	{
		return shader.precisionHint == openfl.display.ShaderPrecision.FAST ? "lowp" : "mediump";
	}

	public static function displayVertex(source:String, tile:Bool, precision:String = "highp"):String
	{
		final openflAttribute = ~/\battribute\s+(?:(?:lowp|mediump|highp)\s+)?\w+\s+openfl_(?:Alpha|ColorMultiplier|ColorOffset|Position|TextureCoord)\s*;/g;
		final attribute = ~/\battribute\b/g;
		final varying = ~/\bvarying\b/g;
		final matrix = ~/\buniform\s+mat4\s+openfl_Matrix\s*;/g;
		final sample = ~/\btexture2D\b/g;
		final main = ~/\bvoid\s+main\s*\(/;
		var translated = stripVersion(source);
		translated = openflAttribute.replace(translated, "");
		translated = attribute.replace(translated, "in");
		translated = varying.replace(translated, "out");
		translated = matrix.replace(translated, "");
		translated = sample.replace(translated, "texture");
		translated = main.replace(translated, "void openfl_vertexMain(");
		return "#version 300 es\nprecision " + precision + " float;\n"
			+ "in vec2 a_position;\nuniform mat3 u_matrix;\nuniform vec3 u_brushX;\nuniform vec3 u_brushY;\nuniform vec4 u_color;\n"
			+ "uniform vec4 openfl_ColorMultiplier;\nuniform vec4 openfl_ColorOffset;\n"
			+ (tile ? "#define openfl_Alpha u_color.a\n" : "#define openfl_Alpha 1.0\n")
			+ "vec4 openfl_Position;\nvec2 openfl_TextureCoord;\nmat4 openfl_Matrix;\n" + translated
			+ "\nvoid main() {\n"
			+ "  vec3 local = vec3(a_position, 1.0);\n"
			+ "  openfl_Position = vec4(a_position, 0.0, 1.0);\n"
			+ "  openfl_TextureCoord = vec2(dot(u_brushX, local), dot(u_brushY, local));\n"
			+ "  openfl_Matrix = mat4(vec4(u_matrix[0].xy, 0.0, 0.0), vec4(u_matrix[1].xy, 0.0, 0.0),"
			+ " vec4(0.0, 0.0, 1.0, 0.0), vec4(u_matrix[2].xy, 0.0, 1.0));\n"
			+ "  openfl_vertexMain();\n}\n";
	}

	public static function displayFragment(source:String, tile:Bool, precision:String = "highp"):String
	{
		final varying = ~/\bvarying\b/g;
		final sample = ~/\btexture2D\b/g;
		final output = ~/\bgl_FragColor\b/g;
		final main = ~/\bvoid\s+main\s*\(/;
		var translated = varying.replace(stripVersion(source), "in");
		translated = sample.replace(translated, "texture");
		translated = output.replace(translated, "openfl_fragmentColor");
		translated = main.replace(translated, "void openfl_fragmentMain(");
		return "#version 300 es\nprecision " + precision + " float;\nuniform vec4 u_color;\nout vec4 openfl_fragmentColor;\n"
			+ translated + "\nvoid main() { openfl_fragmentMain();" + (tile ? "" : " openfl_fragmentColor *= u_color.a;") + " }";
	}

	private static function stripVersion(source:String):String
	{
		return ~/^\s*#version[^\r\n]*[\r\n]+/.replace(source, "");
	}

	public static function quadVertex(source:String):String
	{
		source = StringTools.replace(source, "uniform mat3 u_matrix;", "uniform mat3 u_matrix;\nin vec2 a_openflQuadSource;\nuniform vec2 u_openflQuadTextureSize;");
		return StringTools.replace(source, "vec2(dot(u_brushX, local), dot(u_brushY, local))", "a_openflQuadSource / u_openflQuadTextureSize");
	}

	public static function triangleVertex(source:String):String
	{
		source = StringTools.replace(source, "uniform mat3 u_matrix;", "uniform mat3 u_matrix;\nin vec3 a_openflTriangleUVT;");
		source = StringTools.replace(source, "vec2(dot(u_brushX, local), dot(u_brushY, local))", "a_openflTriangleUVT.xy");
		// Keep the screen position and interpolate UVs with the authored perspective weight.
		return ~/\}\s*$/.replace(source, "  gl_Position /= a_openflTriangleUVT.z;\n}");
	}

	public static final paintVertex = "#version 300 es
		in vec2 a_position;
		uniform mat3 u_matrix;
		uniform vec3 u_brushX;
		uniform vec3 u_brushY;
		out vec2 v_texCoord;
		void main() {
			vec3 local = vec3(a_position, 1.0);
			vec3 clip = u_matrix * local;
			gl_Position = vec4(clip.xy, 0.0, 1.0);
			v_texCoord = vec2(dot(u_brushX, local), dot(u_brushY, local));
		}";

	private static function convert(source:String, inputs:String, setCoordinates:String, flipTexture:Bool, tile:Bool = false,
			samplerMacro:Bool = false):String
	{
		final version = ~/^\s*#version[^\r\n]*[\r\n]+/;
		final coordinate = ~/\bvarying\s+(?:(?:lowp|mediump|highp)\s+)?vec2\s+openfl_TextureCoordv\s*;/g;
		final alpha = ~/\bvarying\s+(?:(?:lowp|mediump|highp)\s+)?float\s+openfl_Alphav\s*;/g;
		final multiplier = ~/\bvarying\s+(?:(?:lowp|mediump|highp)\s+)?vec4\s+openfl_ColorMultiplierv\s*;/g;
		final offset = ~/\bvarying\s+(?:(?:lowp|mediump|highp)\s+)?vec4\s+openfl_ColorOffsetv\s*;/g;
		final texture = ~/\btexture2D\b/g;
		final output = ~/\bgl_FragColor\b/g;
		final main = ~/\bvoid\s+main\s*\(/;
		var translated = version.replace(source, "");
		translated = coordinate.replace(translated, "");
		translated = alpha.replace(translated, "");
		translated = multiplier.replace(translated, "");
		translated = offset.replace(translated, "");
		translated = texture.replace(translated, flipTexture ? "openfl_sampleFilterInput" : "texture");
		translated = output.replace(translated, "openfl_fragmentColor");
		translated = main.replace(translated, "void openfl_fragmentMain(");

		var sample = "";
		if (flipTexture)
		{
			sample = samplerMacro
				? "#define openfl_sampleFilterInput(image, point) texture(image, vec2((point).x, 1.0 - (point).y))\n"
				: "vec4 openfl_sampleFilterInput(sampler2D image, vec2 point) { return texture(image, vec2(point.x, 1.0 - point.y)); }\n";
		}
		final applyAlpha = flipTexture || tile ? "" : " openfl_fragmentColor *= u_color.a;";
		final color = tile
			? "#define openfl_Alphav u_color.a\nuniform vec4 openfl_ColorMultiplierv;\nuniform vec4 openfl_ColorOffsetv;\n"
			: "const float openfl_Alphav = 1.0;\nconst vec4 openfl_ColorMultiplierv = vec4(1.0);\nconst vec4 openfl_ColorOffsetv = vec4(0.0);\n";
		return "#version 300 es\nprecision highp float;\n" + inputs + "\n"
			+ "vec2 openfl_TextureCoordv;\nout vec4 openfl_fragmentColor;\n"
			+ color + sample + translated
			+ "\nvoid main() { " + setCoordinates + " openfl_fragmentMain();" + applyAlpha + " }";
	}
}
#end
