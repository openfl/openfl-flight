package openfl.display._internal;

#if openfl_flight_web
import flight.esm.Texture;
import flight.esm.effects_gl.Contract as Effects;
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
			originalName:String, original:GlTextureRenderTarget, blend:String):Void
	{
		final fragment = Effects.getGlCustomShaderSource(context.state, effect.shaderKey);
		if (fragment == null || (inputs.length < 2 && blend == "normal"))
		{
			runner(context, effect);
			return;
		}

		final targets = new Array<GlTextureRenderTarget>();
		final names:Array<String> = [];
		final textures:Array<WebGLTexture> = [context.source.texture];
		if (inputs.length >= 2) names.push(inputs[0].name);
		try
		{
			for (index in 1...inputs.length)
			{
				final input = inputs[index];
				names.push(input.name);
				if (input.name == originalName && original != null)
				{
					textures.push(original.texture);
					continue;
				}
				if (usesSource(input))
				{
					textures.push(context.source.texture);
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
				textures.push(target.texture);
			}
			drawPass(context, effect, fragment, blend, names, textures);
		}
		catch (error:Dynamic)
		{
			release(context, targets);
			throw error;
		}
		release(context, targets);
	}

	private static function drawPass(context:GlEffectContext, effect:CustomShaderEffect, fragment:String, blend:String,
			names:Array<String>, textures:Array<WebGLTexture>):Void
	{
		final state = context.state;
		final program = Effects.getGlEffectProgram(state, "custom." + effect.shaderKey, fragment);
		GlContract.drawGlFullscreenPass(state, program, cast textures, context.dest, (glContext, binding) -> {
			final gl:Dynamic = glContext;
			switch (blend)
			{
				case "add": gl.blendFunc(gl.ONE, gl.ONE);
				case "multiply": gl.blendFunc(gl.DST_COLOR, gl.ONE_MINUS_SRC_ALPHA);
				case "screen": gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_COLOR);
				case "subtract":
					gl.blendFunc(gl.ONE, gl.ONE);
					gl.blendEquation(gl.FUNC_REVERSE_SUBTRACT);
			}
			for (unit in 0...names.length)
			{
				final location = Effects.getGlEffectUniformLocation(state, binding, names[unit]);
				if (location != null) gl.uniform1i(location, unit);
			}
			for (name in Reflect.fields(effect.uniforms))
			{
				final location = Effects.getGlEffectUniformLocation(state, binding, name);
				if (location == null) continue;
				final value:Dynamic = Reflect.field(effect.uniforms, name);
				if (Std.isOfType(value, Float)) gl.uniform1f(location, value);
				else
					switch (value.length : Int)
					{
						case 1: gl.uniform1f(location, value[0]);
						case 2: gl.uniform2fv(location, value);
						case 3: gl.uniform3fv(location, value);
						case 4: gl.uniform4fv(location, value);
						default: gl.uniform1fv(location, value);
					}
			}
		});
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
		final input = GlContract.resolveGlTexture(state, texture, true, "srgb");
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
