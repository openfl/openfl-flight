package openfl.display._internal;

#if openfl_flight_web
import flight.esm.Texture;
import flight.esm.render_gl.Contract as GlContract;
import flight.esm.types.render_gl.Types.GlEffectContext;
import flight.esm.types.render_gl.Types.GlFullscreenProgram;
import flight.esm.types.render_gl.Types.GlRenderState;
import flight.esm.types.texture_contract.Types.Texture2D;
import js.lib.WeakMap;
import openfl.display.BitmapData;
import openfl.display.BitmapDataChannel;
import openfl.filters.DisplacementMapFilter;
import openfl.geom.Matrix;

/** Applies the four OpenFL displacement edge modes to an offscreen Flight target. **/
@:noCompletion
@:access(openfl.display.BitmapData)
class FlightWebDisplacement
{
	private final textures = new WeakMap<Texture2D>();
	private var program:GlFullscreenProgram;

	public function new(state:GlRenderState)
	{
		GlContract.registerGlRenderStateTeardown(state, state -> {
			if (program != null)
			{
				final gl:Dynamic = state.gl;
				gl.deleteProgram(program.program);
				program = null;
			}
		});
	}

	public function draw(context:GlEffectContext, filter:DisplacementMapFilter, matrix:Matrix, x:Int, y:Int):Void
	{
		final bitmap = filter.mapBitmap;
		var texture = textures.get(bitmap);
		if (texture == null)
		{
			texture = Texture.createTexture2D({sampler: Texture.createPixelArtSampler()});
			textures.set(bitmap, texture);
		}
		Texture.setTextureSource(texture, bitmap.__flightBitmap);
		final mapTexture = GlContract.resolveGlTexture(context.state, texture, false, "srgb");
		if (program == null) program = GlContract.compileGlFullscreenProgram(context.state.gl, FRAGMENT);

		final point = filter.mapPoint;
		var localToMap = matrix.clone();
		localToMap.invert();
		final mapX = localToMap.a * x + localToMap.c * y + localToMap.tx - (point == null ? 0 : point.x);
		final mapY = localToMap.b * x + localToMap.d * y + localToMap.ty - (point == null ? 0 : point.y);
		final mode = switch (filter.mode)
		{
			case CLAMP: 0;
			case COLOR: 1;
			case IGNORE: 2;
			default: 3;
		};
		final alpha = Math.min(1, Math.max(0, filter.alpha));
		final color = filter.color;

		GlContract.drawGlFullscreenPass(context.state, program, [context.source.texture, mapTexture], context.dest, (contextGL, binding) -> {
			final gl:Dynamic = contextGL;
			final p = binding.program;
			gl.uniform2i(gl.getUniformLocation(p, "u_components"), component(filter.componentX), component(filter.componentY));
			gl.uniform2f(gl.getUniformLocation(p, "u_scales"), filter.scaleX, filter.scaleY);
			gl.uniform4f(gl.getUniformLocation(p, "u_mapMatrix"), localToMap.a, localToMap.c, localToMap.b, localToMap.d);
			gl.uniform2f(gl.getUniformLocation(p, "u_mapOffset"), mapX, mapY);
			gl.uniform4f(gl.getUniformLocation(p, "u_scaleMatrix"), matrix.a, matrix.c, matrix.b, matrix.d);
			gl.uniform1i(gl.getUniformLocation(p, "u_mode"), mode);
			gl.uniform4f(gl.getUniformLocation(p, "u_color"), (color >>> 16 & 0xFF) * alpha / 255, (color >>> 8 & 0xFF) * alpha / 255,
				(color & 0xFF) * alpha / 255, alpha);
		});
	}

	private static function component(channel:Int):Int
	{
		return switch (channel)
		{
			case BitmapDataChannel.RED: 0;
			case BitmapDataChannel.GREEN: 1;
			case BitmapDataChannel.BLUE: 2;
			case BitmapDataChannel.ALPHA: 3;
			default: -1;
		};
	}

	private static final FRAGMENT = "#version 300 es
		precision highp float;
		precision highp int;
		in vec2 v_texCoord;
		uniform sampler2D u_texture0;
		uniform sampler2D u_texture1;
		uniform ivec2 u_components;
		uniform vec2 u_scales;
		uniform vec4 u_mapMatrix;
		uniform vec2 u_mapOffset;
		uniform vec4 u_scaleMatrix;
		uniform int u_mode;
		uniform vec4 u_color;
		out vec4 result;
		vec2 transform(vec4 mat, vec2 point) { return vec2(dot(mat.xy, point), dot(mat.zw, point)); }
		vec4 source(ivec2 top, ivec2 size) { return texelFetch(u_texture0, ivec2(top.x, size.y - 1 - top.y), 0); }
		void main() {
			ivec2 size = textureSize(u_texture0, 0);
			ivec2 mapSize = textureSize(u_texture1, 0);
			vec2 point = vec2(v_texCoord.x, 1.0 - v_texCoord.y) * vec2(size);
			ivec2 pixel = ivec2(point);
			ivec2 mapPixel = ivec2(floor(transform(u_mapMatrix, point) + u_mapOffset));
			vec2 center = vec2(128.0);
			vec2 channels = center;
			if (all(greaterThanEqual(mapPixel, ivec2(0))) && all(lessThan(mapPixel, mapSize))) {
				vec4 sampleColor = texelFetch(u_texture1, mapPixel, 0);
				vec3 rgb = sampleColor.a > 0.0 ? clamp(sampleColor.rgb / sampleColor.a, 0.0, 1.0) : vec3(0.0);
				vec4 rgba = round(vec4(rgb, sampleColor.a) * 255.0);
				if (u_components.x >= 0) channels.x = rgba[u_components.x];
				if (u_components.y >= 0) channels.y = rgba[u_components.y];
			}
			vec2 delta = transform(u_scaleMatrix, (channels - center) * u_scales / 256.0);
			ivec2 displaced = ivec2(floor(point + delta));
			if (all(greaterThanEqual(displaced, ivec2(0))) && all(lessThan(displaced, size))) {
				result = source(displaced, size);
			} else if (u_mode == 0) {
				result = source(clamp(displaced, ivec2(0), size - 1), size);
			} else if (u_mode == 1) {
				result = u_color;
			} else if (u_mode == 2) {
				result = source(pixel, size);
			} else {
				result = source(ivec2(mod(vec2(displaced), vec2(size))), size);
			}
		}";
}
#end
