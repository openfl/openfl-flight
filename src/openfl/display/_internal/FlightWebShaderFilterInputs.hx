package openfl.display._internal;

#if openfl_flight_web
import flight.esm.Texture;
import flight.esm.render_gl.Contract as GlContract;
import flight.esm.types.effects_contract.Types.CustomShaderEffect;
import flight.esm.types.render_gl.Types.GlEffectContext;
import flight.esm.types.render_gl.Types.GlEffectRunner;
import flight.esm.types.render_gl.Types.GlFullscreenProgram;
import flight.esm.types.render_gl.Types.GlRenderState;
import flight.esm.types.render_gl.Types.GlTextureRenderTarget;
import flight.esm.types.texture_contract.Types.Texture2D;
import js.html.webgl.Texture as WebGLTexture;
import js.lib.WeakMap;
import openfl.display.BitmapData;
import openfl.display.ShaderInput;

@:noCompletion
@:access(openfl.display.BitmapData)
class FlightWebShaderFilterInputs
{
	private final textures = new WeakMap<Texture2D>();
	private var reflectRows:GlFullscreenProgram;

	public function new(state:GlRenderState)
	{
		GlContract.registerGlRenderStateTeardown(state, state -> {
			if (reflectRows == null) return;
			final gl:Dynamic = state.gl;
			gl.deleteProgram(reflectRows.program);
			reflectRows = null;
		});
	}

	public static function record(inputs:Array<ShaderInput<BitmapData>>, revision:Array<Dynamic>):Void
	{
		for (index in 1...inputs.length)
		{
			final input = inputs[index];
			if (usesSource(input)) continue;
			final bitmap = input.input == null ? null : input.input.__flightBitmap;
			revision.push(bitmap);
			if (bitmap != null) revision.push(bitmap.version);
			revision.push(input.filter);
			revision.push(input.wrap);
		}
	}

	public function draw(context:GlEffectContext, runner:GlEffectRunner, effect:CustomShaderEffect, inputs:Array<ShaderInput<BitmapData>>,
			originalName:String, original:GlTextureRenderTarget):Void
	{
		if (inputs.length < 2)
		{
			runner(context, effect);
			return;
		}

		final targets = new Array<GlTextureRenderTarget>();
		final named:Array<{name:String, texture:WebGLTexture}> = [{name: inputs[0].name, texture: context.source.texture}];
		try
		{
			for (index in 1...inputs.length)
			{
				final input = inputs[index];
				if (input.name == originalName && original != null)
				{
					named.push({name: input.name, texture: original.texture});
					continue;
				}
				if (usesSource(input))
				{
					named.push({name: input.name, texture: context.source.texture});
					continue;
				}
				final bitmap = input.input;
				final valid = bitmap != null && bitmap.__flightBitmap != null;
				final target = GlContract.acquireGlTextureRenderTarget(context.state, context.pool, {
					width: valid ? bitmap.width : 1,
					height: valid ? bitmap.height : 1
				});
				if (target == null) throw "Could not allocate a ShaderFilter input texture.";
				targets.push(target);
				if (valid) copyInput(context.state, bitmap, target);
				configure(context.state, target, input);
				named.push({name: input.name, texture: target.texture});
			}
			Reflect.setField(effect, "openflInputs", named);
			runner(context, effect);
		}
		catch (error:Dynamic)
		{
			release(context, targets);
			throw error;
		}
		release(context, targets);
	}

	private static function usesSource(input:ShaderInput<BitmapData>):Bool
	{
		return input.name == "openfl_Texture" || input.name == "bitmap";
	}

	private function copyInput(state:GlRenderState, bitmap:BitmapData, target:GlTextureRenderTarget):Void
	{
		var texture = textures.get(bitmap);
		if (texture == null)
		{
			texture = Texture.createTexture2D({sampler: Texture.createPixelArtSampler()});
			textures.set(bitmap, texture);
		}
		Texture.setTextureSource(texture, bitmap.__flightBitmap);
		final input = GlContract.resolveGlTexture(state, texture, false, "srgb");
		if (input == null) return;
		if (reflectRows == null) reflectRows = GlContract.compileGlFullscreenProgram(state.gl, REFLECT_ROWS);
		GlContract.drawGlFullscreenPass(state, reflectRows, [input], target, (_, _) -> {});
	}

	private static function configure(state:GlRenderState, target:GlTextureRenderTarget, input:ShaderInput<BitmapData>):Void
	{
		final gl:Dynamic = state.gl;
		final filter = input == null ? (state.allowSmoothing ? gl.LINEAR : gl.NEAREST) : (input.filter == NEAREST ? gl.NEAREST : gl.LINEAR);
		final wrapU = input != null && (input.wrap == REPEAT || input.wrap == REPEAT_U_CLAMP_V) ? gl.REPEAT : gl.CLAMP_TO_EDGE;
		final wrapV = input != null && (input.wrap == REPEAT || input.wrap == CLAMP_U_REPEAT_V) ? gl.REPEAT : gl.CLAMP_TO_EDGE;
		gl.activeTexture(gl.TEXTURE0);
		gl.bindTexture(gl.TEXTURE_2D, target.texture);
		gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, filter);
		gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, filter);
		gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, wrapU);
		gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, wrapV);
		gl.bindTexture(gl.TEXTURE_2D, null);
	}

	private static function release(context:GlEffectContext, targets:Array<GlTextureRenderTarget>):Void
	{
		for (target in targets)
		{
			configure(context.state, target, null);
			GlContract.releaseGlTextureRenderTarget(context.pool, target);
		}
	}

	// Match the bottom-origin rows of the filtered object's render target.
	private static final REFLECT_ROWS = "#version 300 es
		precision highp float;
		precision highp int;
		uniform sampler2D u_texture0;
		out vec4 result;
		void main() {
			ivec2 pixel = ivec2(gl_FragCoord.xy);
			int height = textureSize(u_texture0, 0).y;
			result = texelFetch(u_texture0, ivec2(pixel.x, height - 1 - pixel.y), 0);
		}";
}
#end
