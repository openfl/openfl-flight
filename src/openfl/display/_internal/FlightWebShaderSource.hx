package openfl.display._internal;

#if openfl_flight_web
/** Adapts the fragment-stage GLSL used by the OpenFL display APIs. **/
@:noCompletion
class FlightWebShaderSource
{
	public static function filterFragment(source:String):String
	{
		final webGl2 = ~/^\s*#version\s+300\s+es\b/;
		if (webGl2.match(source)) return source;
		// Flight's render targets use a bottom-origin UV. OpenFL's shader sees top-origin UV.
		return convert(source, "in vec2 v_texCoord;",
			"openfl_TextureCoordv = vec2(v_texCoord.x, 1.0 - v_texCoord.y);", true);
	}

	public static function paintFragment(source:String):String
	{
		return convert(source, "in vec2 v_texCoord;\nuniform vec4 u_color;", "openfl_TextureCoordv = v_texCoord;", false);
	}

	private static function convert(source:String, inputs:String, setCoordinates:String, flipTexture:Bool):String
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

		final sample = flipTexture
			? "vec4 openfl_sampleFilterInput(sampler2D image, vec2 point) { return texture(image, vec2(point.x, 1.0 - point.y)); }\n" : "";
		final applyAlpha = flipTexture ? "" : " openfl_fragmentColor *= u_color.a;";
		return "#version 300 es\nprecision highp float;\n" + inputs + "\n"
			+ "vec2 openfl_TextureCoordv;\nout vec4 openfl_fragmentColor;\n"
			+ "const float openfl_Alphav = 1.0;\nconst vec4 openfl_ColorMultiplierv = vec4(1.0);\nconst vec4 openfl_ColorOffsetv = vec4(0.0);\n"
			+ sample + translated
			+ "\nvoid main() { " + setCoordinates + " openfl_fragmentMain();" + applyAlpha + " }";
	}
}
#end
