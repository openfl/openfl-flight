package openfl.display._internal;

#if openfl_flight_web
import flight.esm.effects_gl.Contract as EffectsContract;
import flight.esm.render_gl.Contract as GlContract;
import flight.esm.types.render_gl.Types.GlRenderState;
import flight.esm.types.render_gl.Types.GlTextureRenderTarget;
import flight.esm.types.render_gl.Types.GlTextureRenderTargetPool;
import haxe.io.Bytes;
import js.html.webgl.WebGL2RenderingContext;
import js.lib.Uint8Array;
import openfl.filters.BitmapFilter;
import openfl.filters.BlurFilter;
import openfl.filters.DropShadowFilter;
import openfl.filters.GlowFilter;
import openfl.geom.ColorTransform;

/**
	The native reference cache kernel of `DisplayFilterChain.applyCacheKernel` on the GPU, so WebGL
	caches match the native Cairo and portable caches byte for byte. It covers blurs, outer glows and
	outer drop shadows that are neither knockout nor hidden-source. Each step reproduces Lime 8.3.2's
	integer StackBlur on packed RGBA bytes, including its ring priming, the packed prefix an offset
	shadow blurs, and Lime's premultiply. Steps whose reference result depends on double precision
	read lookup tables computed on the CPU.
**/
@:noCompletion
@:access(openfl.filters.BitmapFilter)
@:access(openfl.display._internal.DisplayFilterChain)
class FlightWebReferenceFilter
{
	// Cache texture rows run bottom to top; the reference kernel indexes image rows top to bottom.
	private static inline var FLIP = 1;

	public static function qualifies(filter:BitmapFilter):Bool
	{
		if (filter is BlurFilter) return true;
		final glow = Std.downcast(filter, GlowFilter);
		if (glow != null) return !glow.inner && !glow.knockout;
		final shadow = Std.downcast(filter, DropShadowFilter);
		if (shadow != null) return !shadow.inner && !shadow.knockout && !shadow.hideObject;
		return false;
	}

	/** The settings the kernel reads, for cache invalidation. **/
	public static function key(filter:BitmapFilter):String
	{
		final blur = Std.downcast(filter, BlurFilter);
		if (blur != null) return 'blur ${blur.blurX} ${blur.blurY} ${blur.quality}';
		final glow = Std.downcast(filter, GlowFilter);
		if (glow != null) return 'glow ${glow.blurX} ${glow.blurY} ${glow.quality} ${glow.color} ${glow.alpha}';
		final shadow = Std.downcast(filter, DropShadowFilter);
		return 'shadow ${shadow.blurX} ${shadow.blurY} ${shadow.quality} ${shadow.color} ${shadow.alpha} ${shadow.angle} ${shadow.distance}';
	}

	/**
		Filters `input` into `output` (both cleared or fully written). `original` is the unfiltered
		image when the filter draws the object over its effect.
	**/
	public static function apply(state:GlRenderState, pool:GlTextureRenderTargetPool, input:GlTextureRenderTarget, output:GlTextureRenderTarget,
			original:GlTextureRenderTarget, filter:BitmapFilter):Void
	{
		final width = Std.int(input.width);
		final height = Std.int(input.height);
		var offsetX = 0;
		var offsetY = 0;
		var blurX:Float, blurY:Float, quality:Int;
		var color:Null<Int> = null;
		var alpha = 1.0;
		final blur = Std.downcast(filter, BlurFilter);
		final glow = Std.downcast(filter, GlowFilter);
		final shadow = Std.downcast(filter, DropShadowFilter);
		if (blur != null)
		{
			blurX = blur.blurX;
			blurY = blur.blurY;
			quality = blur.quality;
		}
		else if (glow != null)
		{
			blurX = glow.blurX;
			blurY = glow.blurY;
			quality = glow.quality;
			color = glow.color;
			alpha = glow.alpha;
		}
		else
		{
			final radians = shadow.angle * Math.PI / 180;
			offsetX = Std.int(shadow.distance * Math.cos(radians));
			offsetY = Std.int(shadow.distance * Math.sin(radians));
			blurX = shadow.blurX;
			blurY = shadow.blurY;
			quality = shadow.quality;
			color = shadow.color;
			alpha = shadow.alpha;
		}

		// The copy rectangle of DisplayFilterChain.blurCache.
		final clippedX = Std.int(Math.min(0, offsetX));
		final clippedY = Std.int(Math.min(0, offsetY));
		final copyWidth = Std.int(Math.max(0, Math.min(width, width - offsetX) + clippedX));
		final copyHeight = Std.int(Math.max(0, Math.min(height, height - offsetY) + clippedY));
		final sourceX = -clippedX;
		final sourceY = -clippedY;
		final destX = Std.int(Math.max(0, offsetX));
		final destY = Std.int(Math.max(0, offsetY));
		final rawCopy = offsetX == 0 && offsetY == 0;

		final gl:WebGL2RenderingContext = cast state.gl;
		final tables = getTables(gl);
		final glowTable = color == null ? null : createGlowTable(gl, alpha);
		final program = EffectsContract.getGlEffectProgram(state, "openfl.ReferenceFilter", FRAGMENT);
		final size = {width: (width : Float), height: (height : Float)};
		var front = GlContract.acquireGlTextureRenderTarget(state, pool, size);
		var back = GlContract.acquireGlTextureRenderTarget(state, pool, size);
		final originalTexture = original == null ? tables : original.texture;
		try
		{
			function pass(source:Dynamic, dest:Dynamic, mode:Int, setup:(WebGL2RenderingContext, String->Dynamic) -> Void):Void
			{
				GlContract.clearGlRenderTarget(dest, {color: [0, 0, 0, 0]});
				GlContract.drawGlFullscreenPass(state, program, [source, tables, glowTable == null ? tables : glowTable, originalTexture], dest,
					(context, compiled) -> {
						final g:WebGL2RenderingContext = cast context;
						final location = (name:String) -> EffectsContract.getGlEffectUniformLocation(state, compiled, name);
						g.uniform1i(location("u_mode"), mode);
						g.uniform1i(location("u_flip"), FLIP);
						g.uniform2i(location("u_size"), width, height);
						setup(g, location);
					});
			}

			pass(input.texture, front, 0, (g, location) -> {
				g.uniform4i(location("u_copy"), destX, destY, copyWidth, copyHeight);
				g.uniform2i(location("u_sourceOrigin"), sourceX, sourceY);
				g.uniform1i(location("u_raw"), rawCopy ? 1 : 0);
			});

			var radiusX = Math.round(blurX) >> 1;
			var radiusY = Math.round(blurY) >> 1;
			if (copyWidth > 0 && copyHeight > 0 && radiusX >= 0 && radiusY >= 0)
			{
				final iterations = Std.int(Math.max(1, Math.min(3, quality)));
				for (iteration in 0...iterations)
				{
					for (horizontal in [true, false])
					{
						final radius = Std.int(Math.min(256, horizontal ? radiusX : radiusY));
						final diameter = radius * 2 + 1;
						var shift = 0;
						while ((1 << (shift + 1)) <= diameter * 512) shift++;
						final multiplier = Std.int(((1 << shift) + diameter - 1) / diameter);
						final finalPass = !horizontal && iteration == iterations - 1;
						pass(front.texture, back, 1, (g, location) -> {
							g.uniform2i(location("u_logical"), copyWidth, copyHeight);
							g.uniform1i(location("u_radius"), radius);
							g.uniform1i(location("u_multiplier"), multiplier);
							g.uniform1i(location("u_shift"), shift);
							g.uniform1i(location("u_horizontal"), horizontal ? 1 : 0);
							g.uniform1i(location("u_final"), finalPass ? 1 : 0);
						});
						final swap = front;
						front = back;
						back = swap;
					}
				}
			}

			pass(front.texture, output, 2, (g, location) -> {
				g.uniform1i(location("u_colored"), color == null ? 0 : 1);
				final rgb = color == null ? 0 : color & 0xFFFFFF;
				g.uniform3i(location("u_color"), (rgb >> 16) & 0xFF, (rgb >> 8) & 0xFF, rgb & 0xFF);
				g.uniform1i(location("u_preserve"), original == null || color == null ? 0 : 1);
			});
		}
		catch (error:Dynamic)
		{
			GlContract.releaseGlTextureRenderTarget(pool, front);
			GlContract.releaseGlTextureRenderTarget(pool, back);
			if (glowTable != null) gl.deleteTexture(glowTable);
			throw error;
		}
		GlContract.releaseGlTextureRenderTarget(pool, front);
		GlContract.releaseGlTextureRenderTarget(pool, back);
		if (glowTable != null) gl.deleteTexture(glowTable);
	}

	/**
		Applies a cache's effective color transform after its filters, as `DisplayFilterChain.transformColors`
		does for the native and portable caches: Lime's straight-channel tables on premultiplied pixels, with
		the alpha multiplier left to the composite.
	**/
	public static function applyColor(state:GlRenderState, pool:GlTextureRenderTargetPool, target:GlTextureRenderTarget, transform:ColorTransform):Void
	{
		final width = Std.int(target.width);
		final height = Std.int(target.height);
		final gl:WebGL2RenderingContext = cast state.gl;
		final tables = getTables(gl);
		final data = new Uint8Array(256 * 4);
		final rows = [
			DisplayFilterChain.colorTable(transform.redMultiplier, transform.redOffset),
			DisplayFilterChain.colorTable(transform.greenMultiplier, transform.greenOffset),
			DisplayFilterChain.colorTable(transform.blueMultiplier, transform.blueOffset),
			DisplayFilterChain.colorTable(1, transform.alphaOffset)
		];
		rows[3][0] = 0;
		for (row in 0...4)
			for (index in 0...256)
				data[row * 256 + index] = rows[row][index];
		final colorTable = createTable(gl, 256, 4, data);
		final program = EffectsContract.getGlEffectProgram(state, "openfl.ReferenceFilter", FRAGMENT);
		final copy = GlContract.acquireGlTextureRenderTarget(state, pool, {width: (width : Float), height: (height : Float)});
		function pass(source:Dynamic, dest:Dynamic, mode:Int):Void
		{
			GlContract.clearGlRenderTarget(dest, {color: [0, 0, 0, 0]});
			GlContract.drawGlFullscreenPass(state, program, [source, tables, colorTable, tables], dest, (context, compiled) -> {
				final g:WebGL2RenderingContext = cast context;
				g.uniform1i(EffectsContract.getGlEffectUniformLocation(state, compiled, "u_mode"), mode);
				g.uniform1i(EffectsContract.getGlEffectUniformLocation(state, compiled, "u_flip"), FLIP);
				g.uniform2i(EffectsContract.getGlEffectUniformLocation(state, compiled, "u_size"), width, height);
			});
		}
		try
		{
			pass(target.texture, copy, 4);
			pass(copy.texture, target, 3);
		}
		catch (error:Dynamic)
		{
			GlContract.releaseGlTextureRenderTarget(pool, copy);
			gl.deleteTexture(colorTable);
			throw error;
		}
		GlContract.releaseGlTextureRenderTarget(pool, copy);
		gl.deleteTexture(colorTable);
	}

	private static var tablesContext:WebGL2RenderingContext;
	private static var tablesTexture:Dynamic;

	// Row a, column c: the reference's final-pass unpremultiply, min(255, int(c * (255.0 / a))) in doubles.
	private static function getTables(gl:WebGL2RenderingContext):Dynamic
	{
		if (tablesContext == gl && tablesTexture != null) return tablesTexture;
		final data = new Uint8Array(256 * 256);
		for (a in 1...256)
		{
			final scale = 255.0 / a;
			for (c in 0...256)
				data[a * 256 + c] = Std.int(Math.min(255, c * scale));
		}
		tablesTexture = createTable(gl, 256, 256, data);
		tablesContext = gl;
		return tablesTexture;
	}

	// Column a: the glow or shadow alpha, max(0, min(255, floor(a * alpha))) in doubles.
	private static function createGlowTable(gl:WebGL2RenderingContext, alpha:Float):Dynamic
	{
		final data = new Uint8Array(256);
		for (a in 0...256)
			data[a] = Std.int(Math.max(0, Math.min(255, Math.floor(a * alpha))));
		return createTable(gl, 256, 1, data);
	}

	private static function createTable(gl:WebGL2RenderingContext, width:Int, height:Int, data:Uint8Array):Dynamic
	{
		final previous = gl.getParameter(WebGL2RenderingContext.TEXTURE_BINDING_2D);
		final texture = gl.createTexture();
		gl.bindTexture(WebGL2RenderingContext.TEXTURE_2D, texture);
		gl.pixelStorei(WebGL2RenderingContext.UNPACK_ALIGNMENT, 1);
		gl.texImage2D(WebGL2RenderingContext.TEXTURE_2D, 0, WebGL2RenderingContext.R8, width, height, 0, WebGL2RenderingContext.RED,
			WebGL2RenderingContext.UNSIGNED_BYTE, data);
		gl.pixelStorei(WebGL2RenderingContext.UNPACK_ALIGNMENT, 4);
		gl.texParameteri(WebGL2RenderingContext.TEXTURE_2D, WebGL2RenderingContext.TEXTURE_MIN_FILTER, WebGL2RenderingContext.NEAREST);
		gl.texParameteri(WebGL2RenderingContext.TEXTURE_2D, WebGL2RenderingContext.TEXTURE_MAG_FILTER, WebGL2RenderingContext.NEAREST);
		gl.bindTexture(WebGL2RenderingContext.TEXTURE_2D, previous);
		return texture;
	}

	// Every sampler is read in every mode: Flight resolves sampler slots by the active uniforms it finds.
	private static inline var FRAGMENT = "#version 300 es
precision highp float;
precision highp int;
uniform sampler2D u_texture0;
uniform sampler2D u_texture1;
uniform sampler2D u_texture2;
uniform sampler2D u_texture3;
uniform int u_mode;
uniform int u_flip;
uniform ivec2 u_size;
uniform ivec4 u_copy;
uniform ivec2 u_sourceOrigin;
uniform int u_raw;
uniform ivec2 u_logical;
uniform int u_radius;
uniform int u_multiplier;
uniform int u_shift;
uniform int u_horizontal;
uniform int u_final;
uniform int u_colored;
uniform ivec3 u_color;
uniform int u_preserve;
in vec2 v_texCoord;
out vec4 o_color;

ivec2 texel(int x, int y) {
  return ivec2(x, u_flip == 1 ? u_size.y - 1 - y : y);
}

ivec4 fetchImage(sampler2D image, int x, int y) {
  return ivec4(round(texelFetch(image, texel(x, y), 0) * 255.0));
}

// The packed buffer the reference blurs: linear index over the whole image, rows top to bottom.
ivec4 fetchLinear(int index) {
  return fetchImage(u_texture0, index % u_size.x, index / u_size.x);
}

int table(int a, int c) {
  return int(round(texelFetch(u_texture1, ivec2(c, a), 0).r * 255.0));
}

int glowAlpha(int a) {
  return int(round(texelFetch(u_texture2, ivec2(a, 0), 0).r * 255.0));
}

ivec4 premultiplyNative(ivec4 p) {
  if (p.a == 0) return ivec4(0);
  if (p.a == 255) return p;
  int multiplier = (p.a + 1) * 257;
  return ivec4((p.rgb * multiplier) >> 16, p.a);
}

int sampleIndex(int position, int length) {
  int clamped = min(position, length - 1);
  if (u_horizontal == 0 && clamped == 0) clamped = 1;
  return clamped;
}

void main() {
  ivec2 t = ivec2(gl_FragCoord.xy);
  int x = t.x;
  int y = u_flip == 1 ? u_size.y - 1 - t.y : t.y;
  ivec4 tables = ivec4(round(vec4(texelFetch(u_texture1, ivec2(0), 0).r, texelFetch(u_texture2, ivec2(0), 0).r,
    texelFetch(u_texture3, ivec2(0), 0).r, 0.0)));
  if (u_mode == 0) {
    ivec4 pixel = ivec4(0);
    if (x >= u_copy.x && y >= u_copy.y && x < u_copy.x + u_copy.z && y < u_copy.y + u_copy.w) {
      pixel = fetchImage(u_texture0, x - u_copy.x + u_sourceOrigin.x, y - u_copy.y + u_sourceOrigin.y);
      if (u_raw == 0 && pixel.a != 255) {
        pixel = pixel.a == 0 ? ivec4(0) : ivec4(min(ivec3(255), (pixel.rgb * 255) / pixel.a), pixel.a);
      }
    }
    o_color = vec4(pixel) / 255.0 + vec4(tables) * 0.0;
    return;
  }
  if (u_mode == 1) {
    int index = y * u_size.x + x;
    int count = u_logical.x * u_logical.y;
    if (index >= count) {
      o_color = texelFetch(u_texture0, t, 0) + vec4(tables) * 0.0;
      return;
    }
    int lx = index % u_logical.x;
    int ly = index / u_logical.x;
    int position = u_horizontal == 1 ? lx : ly;
    int length = u_horizontal == 1 ? u_logical.x : u_logical.y;
    int base = u_horizontal == 1 ? ly * u_logical.x : lx;
    int stride = u_horizontal == 1 ? 1 : u_logical.x;
    int radius = u_radius;
    int diameter = radius * 2 + 1;
    ivec4 first = fetchLinear(base);
    ivec4 sum = ivec4(0);
    if (position >= diameter) {
      for (int j = position - radius; j <= position + radius; j++) sum += fetchLinear(base + min(length - 1, j) * stride);
    } else {
      // Lime's ring starts primed with the first pixel and the first radius samples; the first
      // diameter outputs remove those primed slots instead of the window's left edge.
      sum = first * (radius + 1);
      for (int k = 1; k <= radius; k++) sum += fetchLinear(base + sampleIndex(k, length) * stride);
      for (int j = radius + 1; j <= position + radius; j++) sum += fetchLinear(base + min(length - 1, j) * stride);
      for (int q = 0; q < position; q++) {
        ivec4 primed;
        if (u_horizontal == 1) {
          if (q == 0) primed = radius == 0 ? first : fetchLinear(base + sampleIndex(radius, length) * stride);
          else if (q <= radius + 1) primed = first;
          else primed = fetchLinear(base + sampleIndex(q - radius - 1, length) * stride);
        } else {
          primed = q <= radius ? first : fetchLinear(base + sampleIndex(q - radius, length) * stride);
        }
        sum -= primed;
      }
    }
    uvec4 scaled = (uvec4(sum) * uint(u_multiplier)) >> uint(u_shift);
    ivec4 result = ivec4(scaled);
    if (u_horizontal == 0 && result.a == 0) result.rgb = ivec3(0);
    else if (u_final == 1) result.rgb = ivec3(table(result.a, result.r), table(result.a, result.g), table(result.a, result.b));
    o_color = vec4(result & 0xFF) / 255.0 + vec4(tables) * 0.0;
    return;
  }
  if (u_mode == 4) {
    o_color = texelFetch(u_texture0, t, 0) + vec4(tables) * 0.0;
    return;
  }
  if (u_mode == 3) {
    // Lime's color transform: straight channels through the tables, then its (alpha + 1) premultiply.
    ivec4 source = fetchImage(u_texture0, x, y);
    int opacity = int(round(texelFetch(u_texture2, ivec2(source.a, 3), 0).r * 255.0));
    ivec3 straight = ivec3(table(source.a, source.r), table(source.a, source.g), table(source.a, source.b));
    ivec3 mapped = ivec3(int(round(texelFetch(u_texture2, ivec2(straight.r, 0), 0).r * 255.0)),
      int(round(texelFetch(u_texture2, ivec2(straight.g, 1), 0).r * 255.0)),
      int(round(texelFetch(u_texture2, ivec2(straight.b, 2), 0).r * 255.0)));
    ivec3 channels = max(ivec3(0), mapped * (opacity + 1) - 1) / 255;
    o_color = vec4(vec3(channels), float(opacity)) / 255.0 + vec4(tables) * 0.0;
    return;
  }
  ivec4 pixel = premultiplyNative(fetchImage(u_texture0, x, y));
  if (u_colored == 1) pixel = premultiplyNative(ivec4(u_color, glowAlpha(pixel.a)));
  if (u_preserve == 1) {
    ivec4 original = fetchImage(u_texture3, x, y);
    int inverse = 255 - original.a;
    pixel = original + (pixel * inverse * 2 + 255) / 510;
  }
  o_color = vec4(pixel & 0xFF) / 255.0 + vec4(tables) * 0.0;
}";
}
#end
