package openfl.filters._internal;

#if (openfl_flight_web || openfl_flight_desktop_filters)
import openfl.display3D.Context3DTextureFilter;
import openfl.filters.BitmapFilter;
import openfl.filters.BitmapFilterShader;
import openfl.filters.ShaderFilter;

private typedef GlowParameters =
{
	final blurX:Float;
	final blurY:Float;
	final horizontalPasses:Int;
	final verticalPasses:Int;
	final passes:Int;
	final offsetX:Float;
	final offsetY:Float;
	final color:Int;
	final alpha:Float;
	final strength:Float;
	final inner:Bool;
	final knockout:Bool;
	final hideObject:Bool;
}

/** Builds the OpenFL alpha blur and combination passes for glow and shadow. **/
@:noCompletion
@:access(openfl.filters.ShaderFilter)
class GlowPasses
{
	public static function create(parameters:GlowParameters):Array<BitmapFilter>
	{
		final filters:Array<BitmapFilter> = [];
		final shade = [(parameters.color >>> 16 & 255) / 255.0, (parameters.color >>> 8 & 255) / 255.0,
			(parameters.color & 255) / 255.0, parameters.alpha];
		final blurCount = parameters.horizontalPasses + parameters.verticalPasses;
		for (pass in 0...parameters.passes)
		{
			final blurPass = pass - (parameters.inner ? 1 : 0);
			if (blurPass < 0)
			{
				filters.push(stageEffect(new ShaderFilter(new InvertAlphaShader()), "openfl.invertAlpha"));
			}
			else if (blurPass < blurCount)
			{
				final shader = new BlurAlphaShader();
				final horizontal = blurPass < parameters.horizontalPasses;
				final axisPass = horizontal ? blurPass : blurPass - parameters.horizontalPasses;
				final radius = 0.5 * (horizontal ? parameters.blurX : parameters.blurY) * Math.pow(0.5, axisPass >> 1);
				shader.data.radius.value = horizontal ? [radius, 0.0] : [0.0, radius];
				shader.data.shade.value = shade;
				shader.data.strength.value = [blurPass == blurCount - 1 ? parameters.strength : 1.0];
				shader.data.openfl_Texture.filter = Context3DTextureFilter.LINEAR;
				filters.push(stageEffect(new ShaderFilter(shader), "openfl.blurAlpha"));
			}
			else
			{
				final shader = new CombineGlowShader();
				shader.data.offset.value = [parameters.offsetX, parameters.offsetY];
				shader.data.innerGlow.value = [parameters.inner];
				shader.data.knockout.value = [parameters.knockout || (parameters.inner && parameters.hideObject)];
				shader.data.hideObject.value = [parameters.hideObject && !parameters.knockout && !parameters.inner];
				shader.data.openfl_Texture.filter = Context3DTextureFilter.LINEAR;
				final filter = new ShaderFilter(shader);
				filter.__flightOriginalInput = "sourceBitmap";
				filters.push(filter);
			}
		}
		return filters;
	}

	/** Marks a single-input pass that can run as a Flight custom shader effect on the desktop Stage. **/
	private static inline function stageEffect(filter:ShaderFilter, key:String):ShaderFilter
	{
		#if openfl_flight_desktop_filters
		filter.__flightEffectKey = key;
		#end
		return filter;
	}
}

private class InvertAlphaShader extends BitmapFilterShader
{
	@:glFragmentSource("
		varying vec2 openfl_TextureCoordv;
		uniform sampler2D openfl_Texture;
		void main() {
			vec4 color = texture2D(openfl_Texture, openfl_TextureCoordv);
			gl_FragColor = vec4(color.rgb, 1.0 - color.a);
		}")
	public function new()
	{
		super();
	}
}

private class BlurAlphaShader extends BitmapFilterShader
{
	@:glFragmentSource("
		varying vec2 openfl_TextureCoordv;
		uniform sampler2D openfl_Texture;
		uniform vec2 radius;
		uniform vec4 shade;
		uniform float strength;
		void main() {
			vec2 uv = openfl_TextureCoordv;
			vec2 stepUV = radius / vec2(textureSize(openfl_Texture, 0));
			float a = texture2D(openfl_Texture, uv).a * 0.39894
				+ (texture2D(openfl_Texture, uv - stepUV * 0.5).a + texture2D(openfl_Texture, uv + stepUV * 0.5).a) * 0.24197
				+ (texture2D(openfl_Texture, uv - stepUV * 0.75).a + texture2D(openfl_Texture, uv + stepUV * 0.75).a) * 0.05399
				+ (texture2D(openfl_Texture, uv - stepUV).a + texture2D(openfl_Texture, uv + stepUV).a) * 0.00443;
			gl_FragColor = shade * clamp(a * strength, 0.0, 1.0);
		}")
	public function new()
	{
		super();
	}
}

private class CombineGlowShader extends BitmapFilterShader
{
	@:glFragmentSource("
		varying vec2 openfl_TextureCoordv;
		uniform sampler2D openfl_Texture;
		uniform sampler2D sourceBitmap;
		uniform vec2 offset;
		uniform bool innerGlow;
		uniform bool knockout;
		uniform bool hideObject;
		void main() {
			vec2 uv = openfl_TextureCoordv;
			vec4 source = texture2D(sourceBitmap, uv);
			vec4 glow = texture2D(openfl_Texture, uv - offset / vec2(textureSize(openfl_Texture, 0)));
			if (innerGlow) {
				gl_FragColor = knockout ? glow * source.a : vec4(source.rgb * (1.0 - glow.a) + glow.rgb * source.a, source.a);
			} else if (hideObject) {
				gl_FragColor = glow;
			} else {
				gl_FragColor = glow * (1.0 - source.a) + (knockout ? vec4(0.0) : source);
			}
		}")
	public function new()
	{
		super();
	}
}
#end
