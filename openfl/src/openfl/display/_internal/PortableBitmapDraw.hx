package openfl.display._internal;

#if (flight >= "0.6.0" && (hl || cpp || (js && flight_esm)))
import haxe.io.Bytes;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.BlendMode;
import openfl.display.DisplayObject;
import openfl.display.DisplayObjectContainer;
import openfl.display.SimpleButton;
import openfl.display.Tilemap;
import openfl.events.RenderEvent;
import openfl.filters.BevelFilter;
import openfl.filters.ShaderFilter;
import openfl.geom.ColorTransform;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

private class Unsupported
{
	public final reason:String;

	public function new(reason:String) this.reason = reason;
}

/**
	`BitmapData.draw` for targets without a scene renderer, such as Flight
	ESM in Node.

	It follows the native Cairo capture in `FlightCairoBitmapDraw` step by
	step and composites premultiplied pixels with pixman's integer
	arithmetic, so pixel-aligned bitmap trees produce Cairo's bytes. Where
	Cairo keeps an OpenFL 9.5.2 behavior that Flash does not share, this
	path follows Flash: a container with a blend mode composites as a group,
	a mask and its maskee that both cache as bitmaps mask by alpha, and a
	bitmap mask uses each Bitmap's own transform.

	Content with no portable rasterizer is refused as a whole and the
	destination is left unchanged: vector graphics, text, video, tilemaps,
	buttons, shaders, render-event listeners and the blend modes Cairo cannot
	express. Clips and masks must land on whole pixels. Bitmaps drawn with a
	scale, rotation or fractional offset are resampled through Flight's
	bitmap transform, which can differ from Cairo's filter by a level.
**/
@:noCompletion
@:access(openfl.display.Bitmap)
@:access(openfl.display.BitmapData)
@:access(openfl.display.DisplayObject)
@:access(openfl.filters.BevelFilter)
@:access(openfl.geom.ColorTransform)
@:access(openfl.geom.Matrix)
@:access(openfl.geom.Transform)
@:access(openfl.display.Graphics)
class PortableBitmapDraw
{
	private final width:Int;
	private final height:Int;
	private var pixels:Bytes;
	// Per-pixel clip coverage; null draws everywhere.
	private var coverage:Bytes;
	private final rootSource:DisplayObject;
	private final rootMatrix:Matrix;
	private static inline final CENTER_TIE_BIAS = 1e-7;

	private final smoothing:Bool;
	private var colorCompensation:ColorTransform;

	private function new(width:Int, height:Int, pixels:Bytes, rootSource:DisplayObject, rootMatrix:Matrix, smoothing:Bool)
	{
		this.width = width;
		this.height = height;
		this.pixels = pixels;
		this.rootSource = rootSource;
		this.rootMatrix = rootMatrix;
		this.smoothing = smoothing;
	}

	/**
		Draws `source` straight into `destination`. Returns false, leaving
		the destination unchanged, when the tree holds content this path
		cannot render.
	**/
	public static function draw(destination:BitmapData, source:DisplayObject, matrix:Matrix, clip:Rectangle, smoothing:Bool):Bool
	{
		if (destination.width <= 0 || destination.height <= 0) return true;
		final pixels = FlightCairoFilterPixels.read(destination);
		if (!render(pixels, destination.width, destination.height, source, matrix, clip, smoothing)) return false;
		FlightCairoFilterPixels.write(destination, pixels);
		return true;
	}

	/** Renders `source` into premultiplied RGBA `pixels`. Returns false and leaves them unchanged when the tree is unsupported. **/
	public static function render(pixels:Bytes, width:Int, height:Int, source:DisplayObject, matrix:Matrix, clip:Rectangle, smoothing:Bool):Bool
	{
		final root = matrix == null ? new Matrix() : matrix.clone();
		if (source.__scrollRect != null) root.__translateTransformed(-source.__scrollRect.x, -source.__scrollRect.y);
		final work = pixels.sub(0, pixels.length);
		final draw = new PortableBitmapDraw(width, height, work, source, root, smoothing);
		final worldColor = getWorldColor(source);
		draw.colorCompensation = invertColor(worldColor);
		final wasVisible = source.visible;
		if (!wasVisible) source.visible = true;
		try
		{
			if (clip != null) draw.pushRectangle(clip.x, clip.y, clip.width, clip.height, new Matrix());
			draw.drawNode(source, root, 1, false, worldColor);
		}
		catch (unsupported:Unsupported)
		{
			if (!wasVisible) source.visible = false;
			return false;
		}
		catch (error:Dynamic)
		{
			if (!wasVisible) source.visible = false;
			throw error;
		}
		if (!wasVisible) source.visible = false;
		pixels.blit(0, work, 0, work.length);
		return true;
	}

	private static inline function refuse(reason:String):Dynamic
	{
		throw new Unsupported(reason);
	}

	private function drawNode(source:DisplayObject, matrix:Matrix, alpha:Float, cacheRoot:Bool, worldColor:ColorTransform):Void
	{
		checkSupported(source);
		final blend = source.blendMode;
		final scrollRect = source.__scrollRect;
		final mask = cacheRoot ? null : source.__mask;
		final colorTransform = cacheRoot ? null : combineTransforms(worldColor, colorCompensation);
		if (!cacheRoot && (source.cacheAsBitmap || colorTransform != null))
		{
			drawCache(source, matrix, alpha, blend, mask, colorTransform, worldColor);
			return;
		}

		// Flash composites a blended container as one group over the backdrop.
		final group = !cacheRoot && blend != NORMAL && blend != LAYER && source is DisplayObjectContainer;
		final backdrop = pixels;
		final saved = coverage;
		if (group)
		{
			pushClips(scrollRect, matrix, mask, source);
			pixels = Bytes.alloc(width * height * 4);
			coverage = null;
		}
		final leafBlend = group ? NORMAL : blend;

		if (!cacheRoot && source.opaqueBackground != null)
		{
			final backgroundWidth = source.width;
			final backgroundHeight = source.height;
			if (backgroundWidth > 0 && backgroundHeight > 0 && alpha > 0)
			{
				final previous = group ? null : pushClips(scrollRect, matrix, mask, source);
				fillRectangle(0, 0, backgroundWidth, backgroundHeight, matrix, 0xFF000000 | source.opaqueBackground, leafBlend);
				if (!group) coverage = previous;
			}
		}
		if (source is Bitmap)
		{
			final bitmap:Bitmap = cast source;
			final data = bitmap.bitmapData;
			if (data != null && data.__bitmap != null && data.width > 0 && data.height > 0)
			{
				final previous = group ? null : pushClips(scrollRect, matrix, mask, source);
				paintPixels(FlightCairoFilterPixels.read(data), data.width, data.height, matrix, alpha, smoothing && bitmap.smoothing, leafBlend);
				if (!group) coverage = previous;
			}
		}
		if (source.__children != null)
		{
			final previous = group ? null : pushClips(scrollRect, matrix, mask, source);
			for (child in source.__children)
				drawChild(child, matrix, alpha, combineColor(child, worldColor));
			if (!group) coverage = previous;
		}

		if (group)
		{
			final layer = pixels;
			pixels = backdrop;
			pushClips(scrollRect, matrix, mask, source);
			compositeLayer(layer, 0, 0, width, height, 1, blend);
			coverage = saved;
		}
	}

	private function drawChild(child:DisplayObject, matrix:Matrix, alpha:Float, color:ColorTransform):Void
	{
		if (!child.visible || child.alpha <= 0 || child.__isMask) return;
		final childMatrix = child.__transform.clone();
		childMatrix.concat(matrix);
		scrollTransform(childMatrix, child.__scrollRect);
		drawNode(child, childMatrix, alpha * child.alpha, false, color);
	}

	private function checkSupported(source:DisplayObject):Void
	{
		if (!(source is Bitmap || source is DisplayObjectContainer) || source is SimpleButton || source is Tilemap
			|| source is openfl.text.TextField)
			refuse("content without a portable rasterizer");
		if (source.__graphics != null && source.__graphics.__visible) refuse("vector graphics");
		if (source.__cacheAsBitmapMatrix != null) refuse("cacheAsBitmapMatrix");
		for (type in [RenderEvent.RENDER_CAIRO, RenderEvent.RENDER_CANVAS, RenderEvent.RENDER_DOM, RenderEvent.RENDER_OPENGL])
			if (source.hasEventListener(type)) refuse("render events");
		if (source.__filters != null)
			for (filter in source.__filters)
				if (filter is ShaderFilter) refuse("shader filters");
		switch (source.blendMode)
		{
			case NORMAL, LAYER, ADD, MULTIPLY, SCREEN, OVERLAY, DARKEN, LIGHTEN, HARDLIGHT, DIFFERENCE:
			default: refuse("blend mode " + source.blendMode);
		}
	}

	private function drawCache(source:DisplayObject, matrix:Matrix, alpha:Float, blend:BlendMode, mask:DisplayObject, colorTransform:ColorTransform,
			worldColor:ColorTransform):Void
	{
		final basis = matrix.clone();
		basis.tx = basis.ty = 0;
		final bounds = new Rectangle();
		source.__getFilterBounds(bounds, basis);
		if (bounds.isEmpty()) return;
		if (source.__filters != null)
		{
			var artwork:Rectangle = null;
			for (filter in source.__filters)
			{
				final bevel = Std.downcast(filter, BevelFilter);
				if (bevel == null || bevel.type == "inner") continue;
				if (artwork == null)
				{
					artwork = new Rectangle();
					source.__getRenderBounds(artwork, basis);
				}
				// Both shifted samples contribute outside the original artwork.
				final padding = bevel.__getRasterPadding();
				final expanded = artwork.clone();
				expanded.inflate(padding.x, padding.y);
				bounds.copyFrom(bounds.union(expanded));
			}
		}
		final cacheWidth = Math.ceil(bounds.width + 1);
		final cacheHeight = Math.ceil(bounds.height + 1);
		final left = bounds.x > 0 ? Math.ceil(bounds.x) : Math.floor(bounds.x);
		final top = bounds.y > 0 ? Math.ceil(bounds.y) : Math.floor(bounds.y);
		final cachePixels = Bytes.alloc(cacheWidth * cacheHeight * 4);
		if (source.opaqueBackground != null)
		{
			final color = 0xFF000000 | source.opaqueBackground;
			for (index in 0...cacheWidth * cacheHeight)
				setPixel(cachePixels, index * 4, color);
		}
		final cacheMatrix = basis.clone();
		cacheMatrix.translate(-left, -top);
		// The cache root's own placement maps onto the cache origin.
		final placementRoot = matrix.clone();
		placementRoot.invert();
		final cacheRootMatrix = rootMatrix.clone();
		cacheRootMatrix.concat(placementRoot);
		cacheRootMatrix.concat(cacheMatrix);
		final cache = new PortableBitmapDraw(cacheWidth, cacheHeight, cachePixels, rootSource, cacheRootMatrix, smoothing);
		cache.colorCompensation = invertColor(colorTransform);
		cache.drawNode(source, cacheMatrix, 1, true, worldColor);

		var result = cache.pixels;
		final color = colorTransform?.__clone();
		// Flash multiplies alpha before adding alphaOffset, so an alpha offset bakes alpha into the cache.
		final bakedAlpha = color != null && color.alphaOffset != 0 ? Math.max(0, Math.min(1, alpha)) : 1.0;
		if (source.__filters != null || color != null)
		{
			final bitmap = new BitmapData(cacheWidth, cacheHeight, true, 0);
			#if js
			// Keep the cache premultiplied, as native storage is, so the filter chain sees exact bytes.
			bitmap.__replaceBitmap(BitmapStorage.createPremultiplied(cacheWidth, cacheHeight, 0));
			#end
			try
			{
				FlightCairoFilterPixels.write(bitmap, result);
				if (source.__filters != null)
					DisplayFilterChain.apply(bitmap, source, basis, left, top, 1, Math.ceil(bounds.width), Math.ceil(bounds.height));
				if (color != null)
				{
					color.alphaMultiplier = bakedAlpha;
					DisplayFilterChain.transformColors(bitmap, color);
				}
				result = FlightCairoFilterPixels.read(bitmap);
			}
			catch (error:Dynamic)
			{
				bitmap.dispose();
				throw error;
			}
			bitmap.dispose();
		}

		final placement = new Matrix(1, 0, 0, 1, matrix.tx + left, matrix.ty + top);
		final previous = pushClips(null, matrix, mask, source);
		paintPixels(result, cacheWidth, cacheHeight, placement, bakedAlpha == 1 ? alpha : 1, smoothing, blend);
		coverage = previous;
	}

	// Clips

	private function pushClips(scrollRect:Rectangle, matrix:Matrix, mask:DisplayObject, owner:DisplayObject):Bytes
	{
		final previous = coverage;
		if (scrollRect != null) pushRectangle(scrollRect.x, scrollRect.y, scrollRect.width, scrollRect.height, matrix);
		if (mask != null)
		{
			final maskMatrix = getMaskMatrix(mask);
			if (owner.cacheAsBitmap && mask.cacheAsBitmap) pushAlphaMask(mask, maskMatrix);
			else pushMaskShape(mask, maskMatrix);
		}
		return previous;
	}

	private function pushRectangle(x:Float, y:Float, rectangleWidth:Float, rectangleHeight:Float, matrix:Matrix):Void
	{
		final shape = Bytes.alloc(width * height);
		addRectangle(shape, x, y, rectangleWidth, rectangleHeight, matrix);
		intersect(shape);
	}

	private function addRectangle(shape:Bytes, x:Float, y:Float, rectangleWidth:Float, rectangleHeight:Float, matrix:Matrix):Void
	{
		final area = pixelRectangle(x, y, rectangleWidth, rectangleHeight, matrix, "clip");
		if (area == null) return;
		for (row in area.top...area.bottom)
			shape.fill(row * width + area.left, area.right - area.left, 0xFF);
	}

	// A mask without bitmap caching clips to the mask's shape. A Bitmap contributes its rectangle.
	private function pushMaskShape(mask:DisplayObject, matrix:Matrix):Void
	{
		final shape = Bytes.alloc(width * height);
		addMaskShape(shape, mask, matrix);
		intersect(shape);
	}

	private function addMaskShape(shape:Bytes, mask:DisplayObject, matrix:Matrix):Void
	{
		if (mask.__graphics != null && mask.__graphics.__visible) refuse("vector mask");
		if (mask is Bitmap)
		{
			final data = (cast mask : Bitmap).bitmapData;
			if (data != null) addRectangle(shape, 0, 0, data.width, data.height, matrix);
		}
		else if (mask is DisplayObjectContainer)
		{
			for (child in mask.__children)
			{
				final childMatrix = child.__transform.clone();
				childMatrix.concat(matrix);
				addMaskShape(shape, child, childMatrix);
			}
		}
		else
			refuse("mask content without a portable rasterizer");
	}

	// Flash masks by alpha when both the mask and the masked object cache as bitmaps.
	private function pushAlphaMask(mask:DisplayObject, matrix:Matrix):Void
	{
		final layer = new PortableBitmapDraw(width, height, Bytes.alloc(width * height * 4), mask, matrix, smoothing);
		final worldColor = getWorldColor(mask);
		layer.colorCompensation = invertColor(worldColor);
		final wasMask = mask.__isMask;
		mask.__isMask = false;
		try
			layer.drawNode(mask, matrix, 1, false, worldColor)
		catch (error:Dynamic)
		{
			mask.__isMask = wasMask;
			throw error;
		}
		mask.__isMask = wasMask;
		final shape = Bytes.alloc(width * height);
		for (index in 0...width * height)
			shape.set(index, layer.pixels.get(index * 4 + 3));
		intersect(shape);
	}

	private function intersect(shape:Bytes):Void
	{
		if (coverage != null)
			for (index in 0...shape.length)
				shape.set(index, mul(shape.get(index), coverage.get(index)));
		coverage = shape;
	}

	private function getMaskMatrix(mask:DisplayObject):Matrix
	{
		if (mask == rootSource) return rootMatrix.clone();
		final local = mask.__transform.clone();
		scrollTransform(local, mask.__scrollRect);
		final matrix = local.clone();
		var ancestor = mask.parent;
		while (ancestor != null)
		{
			if (ancestor == rootSource)
			{
				matrix.concat(rootMatrix);
				return matrix;
			}
			final parentMatrix = ancestor.__transform.clone();
			scrollTransform(parentMatrix, ancestor.__scrollRect);
			matrix.concat(parentMatrix);
			ancestor = ancestor.parent;
		}
		return local;
	}

	// Pixel area covered by a rectangle that lands on whole pixels; anything else is refused.
	private function pixelRectangle(x:Float, y:Float, rectangleWidth:Float, rectangleHeight:Float, matrix:Matrix,
			what:String):{left:Int, top:Int, right:Int, bottom:Int}
	{
		if (matrix.b != 0 || matrix.c != 0) refuse('rotated $what');
		final x0 = matrix.a * x + matrix.tx;
		final x1 = matrix.a * (x + rectangleWidth) + matrix.tx;
		final y0 = matrix.d * y + matrix.ty;
		final y1 = matrix.d * (y + rectangleHeight) + matrix.ty;
		final left = Math.min(x0, x1);
		final right = Math.max(x0, x1);
		final top = Math.min(y0, y1);
		final bottom = Math.max(y0, y1);
		if (left != Math.ffloor(left) || right != Math.ffloor(right) || top != Math.ffloor(top) || bottom != Math.ffloor(bottom))
			refuse('$what between pixels');
		final result = {
			left: Std.int(Math.max(0, Math.min(width, left))),
			top: Std.int(Math.max(0, Math.min(height, top))),
			right: Std.int(Math.max(0, Math.min(width, right))),
			bottom: Std.int(Math.max(0, Math.min(height, bottom)))
		};
		return result.left >= result.right || result.top >= result.bottom ? null : result;
	}

	// Painting

	private function fillRectangle(x:Float, y:Float, rectangleWidth:Float, rectangleHeight:Float, matrix:Matrix, color:Int, blend:BlendMode):Void
	{
		final area = pixelRectangle(x, y, rectangleWidth, rectangleHeight, matrix, "background");
		if (area == null) return;
		final source = Bytes.alloc(4);
		setPixel(source, 0, color);
		for (row in area.top...area.bottom)
			for (column in area.left...area.right)
				composite(row * width + column, source, 0, 0xFF, blend);
	}

	private function paintPixels(source:Bytes, sourceWidth:Int, sourceHeight:Int, matrix:Matrix, alpha:Float, smooth:Bool, blend:BlendMode):Void
	{
		if (matrix.a == 1 && matrix.b == 0 && matrix.c == 0 && matrix.d == 1 && matrix.tx == Math.ffloor(matrix.tx)
			&& matrix.ty == Math.ffloor(matrix.ty))
		{
			compositeLayer(source, Std.int(matrix.tx), Std.int(matrix.ty), sourceWidth, sourceHeight, alpha, blend);
			return;
		}
		if (Math.abs(matrix.a * matrix.d - matrix.b * matrix.c) < 1e-12) return;
		compositeLayer(resample(source, sourceWidth, sourceHeight, matrix, smooth), 0, 0, width, height, alpha, blend);
	}

	private function resample(source:Bytes, sourceWidth:Int, sourceHeight:Int, matrix:Matrix, smooth:Bool):Bytes
	{
		final inverse = matrix.clone();
		inverse.invert();
		// Flight maps a destination pixel index through the matrix and rounds (nearest) or floors
		// (bilinear) the result. Flash and Cairo sample at pixel centers, which is the index plus
		// one half mapped through the inverse, minus one half for the source index. The small bias
		// keeps exact half ties identical in the TypeScript and Rust rounding.
		final shift = -0.5 + CENTER_TIE_BIAS;
		inverse.tx += 0.5 * (inverse.a + inverse.c) + shift;
		inverse.ty += 0.5 * (inverse.b + inverse.d) + shift;
		final input = BitmapStorage.create(sourceWidth, sourceHeight, 0);
		final output = BitmapStorage.create(width, height, 0);
		try
		{
			BitmapStorage.writeRegion(input, new Rectangle(0, 0, sourceWidth, sourceHeight), source);
			#if (hl || cpp)
			NativeBitmapOperations.transformBitmap(NativeBitmapOperations.createBitmapRegion(output), NativeBitmapOperations.createBitmapRegion(input),
				[inverse.a, inverse.b, inverse.c, inverse.d, inverse.tx, inverse.ty], "transparent", smooth ? "bilinear" : "nearest");
			#else
			flight.esm.Bitmap.transformBitmap(flight.esm.Bitmap.createBitmapRegion(output), flight.esm.Bitmap.createBitmapRegion(input),
				[inverse.a, inverse.b, inverse.c, inverse.d, inverse.tx, inverse.ty], "transparent", smooth ? "bilinear" : "nearest");
			#end
			final result = BitmapStorage.readRegion(output, 0, 0, width, height);
			BitmapStorage.dispose(input);
			BitmapStorage.dispose(output);
			return result;
		}
		catch (error:Dynamic)
		{
			BitmapStorage.dispose(input);
			BitmapStorage.dispose(output);
			throw error;
		}
	}

	private function compositeLayer(source:Bytes, x:Int, y:Int, sourceWidth:Int, sourceHeight:Int, alpha:Float, blend:BlendMode):Void
	{
		// Cairo hands pixman an 8-bit solid mask from its 16-bit color.
		final opacity = alpha >= 1 ? 0xFF : Std.int(Math.ffloor(Math.max(0, alpha) * 65535 + 0.5)) >> 8;
		if (opacity == 0) return;
		final left = Std.int(Math.max(0, x));
		final top = Std.int(Math.max(0, y));
		final right = Std.int(Math.min(width, x + sourceWidth));
		final bottom = Std.int(Math.min(height, y + sourceHeight));
		for (row in top...bottom)
			for (column in left...right)
				composite(row * width + column, source, ((row - y) * sourceWidth + column - x) * 4, opacity, blend);
	}

	private function composite(index:Int, source:Bytes, offset:Int, opacity:Int, blend:BlendMode):Void
	{
		var mask = opacity;
		if (coverage != null)
		{
			mask = mul(mask, coverage.get(index));
			if (mask == 0) return;
		}
		var sr = source.get(offset);
		var sg = source.get(offset + 1);
		var sb = source.get(offset + 2);
		var sa = source.get(offset + 3);
		if (mask != 0xFF)
		{
			sr = mul(sr, mask);
			sg = mul(sg, mask);
			sb = mul(sb, mask);
			sa = mul(sa, mask);
		}
		final target = index * 4;
		final dr = pixels.get(target);
		final dg = pixels.get(target + 1);
		final db = pixels.get(target + 2);
		final da = pixels.get(target + 3);
		switch (blend)
		{
			case ADD:
				setChannels(target, saturate(sr + dr), saturate(sg + dg), saturate(sb + db), saturate(sa + da));
			case MULTIPLY:
				final isa = 255 - sa;
				final ida = 255 - da;
				setChannels(target, saturate(saturate(mul(sr, ida) + mul(dr, isa)) + mul(dr, sr)),
					saturate(saturate(mul(sg, ida) + mul(dg, isa)) + mul(dg, sg)), saturate(saturate(mul(sb, ida) + mul(db, isa)) + mul(db, sb)),
					saturate(saturate(mul(sa, ida) + mul(da, isa)) + mul(da, sa)));
			case SCREEN, OVERLAY, DARKEN, LIGHTEN, HARDLIGHT, DIFFERENCE:
				final isa = 255 - sa;
				final ida = 255 - da;
				final ra = da * 0xFF + sa * 0xFF - sa * da;
				final rr = isa * dr + ida * sr + separable(blend, dr, da, sr, sa);
				final rg = isa * dg + ida * sg + separable(blend, dg, da, sg, sa);
				final rb = isa * db + ida * sb + separable(blend, db, da, sb, sa);
				setChannels(target, divOne(clamp(rr)), divOne(clamp(rg)), divOne(clamp(rb)), divOne(clamp(ra)));
			default:
				final isa = 255 - sa;
				setChannels(target, saturate(sr + mul(dr, isa)), saturate(sg + mul(dg, isa)), saturate(sb + mul(db, isa)), saturate(sa + mul(da, isa)));
		}
	}

	// pixman's PDF separable blend terms, scaled by 255 * 255.
	private static function separable(blend:BlendMode, d:Int, ad:Int, s:Int, as:Int):Int
	{
		return switch (blend)
		{
			case SCREEN: s * ad + d * as - s * d;
			case OVERLAY: 2 * d < ad ? 2 * s * d : as * ad - 2 * (ad - d) * (as - s);
			case DARKEN:
				final source = ad * s;
				final destination = as * d;
				source > destination ? destination : source;
			case LIGHTEN:
				final source = ad * s;
				final destination = as * d;
				source > destination ? source : destination;
			case HARDLIGHT: 2 * s < as ? 2 * s * d : as * ad - 2 * (ad - d) * (as - s);
			case DIFFERENCE:
				final dcasa = d * as;
				final scada = s * ad;
				scada < dcasa ? dcasa - scada : scada - dcasa;
			default: s * d;
		};
	}

	private inline function setChannels(target:Int, r:Int, g:Int, b:Int, a:Int):Void
	{
		pixels.set(target, r);
		pixels.set(target + 1, g);
		pixels.set(target + 2, b);
		pixels.set(target + 3, a);
	}

	private static inline function setPixel(bytes:Bytes, offset:Int, argb:Int):Void
	{
		bytes.set(offset, (argb >>> 16) & 0xFF);
		bytes.set(offset + 1, (argb >>> 8) & 0xFF);
		bytes.set(offset + 2, argb & 0xFF);
		bytes.set(offset + 3, argb >>> 24);
	}

	private static inline function mul(value:Int, alpha:Int):Int
	{
		final t = value * alpha + 0x80;
		return ((t >> 8) + t) >> 8;
	}

	private static inline function divOne(value:Int):Int
	{
		return (value + 0x80 + ((value + 0x80) >> 8)) >> 8;
	}

	private static inline function clamp(value:Int):Int
	{
		return value < 0 ? 0 : value > 255 * 255 ? 255 * 255 : value;
	}

	private static inline function saturate(value:Int):Int
	{
		return value > 255 ? 255 : value;
	}

	// Color transforms, following FlightCairoBitmapDraw.

	private static function scrollTransform(matrix:Matrix, scrollRect:Rectangle):Void
	{
		if (scrollRect != null) matrix.__translateTransformed(-scrollRect.x, -scrollRect.y);
	}

	private static inline function hasColorTransform(source:DisplayObject):Bool
	{
		return source.__objectTransform != null && !source.__objectTransform.__colorTransform.__isDefault(true);
	}

	private static function combineColor(source:DisplayObject, inherited:ColorTransform):ColorTransform
	{
		if (!hasColorTransform(source)) return inherited;
		final local = source.__objectTransform.__colorTransform;
		return inherited == null ? local.__clone() : combineTransforms(local, inherited);
	}

	private static function combineTransforms(local:ColorTransform, inherited:ColorTransform):ColorTransform
	{
		if (local == null) return inherited;
		if (inherited == null) return local;
		final color = local.__clone();
		color.__combine(inherited);
		return color.__isDefault(true) ? null : color;
	}

	private static function getWorldColor(source:DisplayObject):ColorTransform
	{
		var color:ColorTransform = null;
		var object = source;
		while (object != null)
		{
			if (hasColorTransform(object))
			{
				final local = object.__objectTransform.__colorTransform;
				if (color == null) color = local.__clone();
				else color.__combine(local);
			}
			object = object.parent;
		}
		return color != null && color.__isDefault(true) ? null : color;
	}

	private static function invertColor(color:ColorTransform):ColorTransform
	{
		if (color == null) return null;
		final inverted = color.__clone();
		inverted.__invert();
		return inverted.__isDefault(true) ? null : inverted;
	}
}
#end
