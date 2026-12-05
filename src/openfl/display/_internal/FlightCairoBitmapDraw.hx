package openfl.display._internal;

#if (openfl_flight_native_host && (hl || cpp))
import flighthost.CairoImageContext;
import haxe.io.Bytes;
import haxe.io.FPHelper;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.BlendMode;
import openfl.display.CairoRenderer;
import openfl.display.DisplayObject;
import openfl.display.DisplayObjectContainer;
#if openfl_flight_desktop_graphics_raster
import openfl.display.Graphics;
#end
import openfl.display.Shape;
import openfl.display.Stage;
import openfl.display.StageQuality;
import openfl.events.RenderEvent;
import openfl.geom.ColorTransform;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

/** Composites software display-list draws and Cairo listeners into the same destination. **/
@:noCompletion
@:access(openfl.display.Bitmap)
@:access(openfl.display.BitmapData)
@:access(openfl.display.CairoRenderer)
@:access(openfl.display.DisplayObject)
@:access(openfl.display.DisplayObjectRenderer)
@:access(openfl.display.Graphics)
@:access(openfl.geom.Matrix)
class FlightCairoBitmapDraw
{
	private final context:CairoImageContext;
	private final bitmapTarget:BitmapData;
	private final renderer:CairoRenderer;
	private final rootSource:DisplayObject;
	private final rootMatrix:Matrix;

	private function new(context:CairoImageContext, bitmapTarget:BitmapData, rootSource:DisplayObject, rootMatrix:Matrix,
			worldTransform:Matrix, blend:BlendMode, smoothing:Bool, ?renderer:CairoRenderer)
	{
		this.context = context;
		this.bitmapTarget = bitmapTarget;
		this.rootSource = rootSource;
		this.rootMatrix = rootMatrix;
		this.renderer = renderer ?? new CairoRenderer(context);
		this.renderer.__worldTransform = worldTransform;
		this.renderer.__overrideBlendMode = blend;
		this.renderer.__allowSmoothing = smoothing;
	}

	public static function draw(destination:BitmapData, source:DisplayObject, matrix:Matrix, colorTransform:ColorTransform,
			blend:BlendMode, clip:Rectangle, smoothing:Bool):Bool
	{
		if (destination.width <= 0 || destination.height <= 0 || inspect(source, true) != DRAW_EVENTS) return false;
		final root = source.stage == null ? source.__transform.clone() : source.__getRenderTransform();
		final scrollRect = source.__scrollRect;
		if (source.stage == null) scrollTransform(root, scrollRect);
		final transform = root.clone();
		transform.invert();
		if (matrix != null) transform.concat(matrix);
		if (scrollRect != null) transform.translate(-scrollRect.x, -scrollRect.y);
		final pixels = readPixels(destination);
		final context = new CairoImageContext(destination.width, destination.height);
		final wasVisible = source.visible;
		if (!wasVisible) source.visible = true;
		try
		{
			context.replacePixels(pixels);
			if (clip != null)
			{
				context.rectangle(clip.x, clip.y, clip.width, clip.height);
				context.clip();
			}
			if (!smoothing) context.setAntialias(1); // CAIRO_ANTIALIAS_NONE
			final draw = new FlightCairoBitmapDraw(context, destination, source, root, transform, blend, smoothing);
			if (colorTransform == null)
				draw.drawNode(source, root, 1, NORMAL);
			else
				draw.drawWithColorTransform(source, colorTransform);
			context.copyPixels(pixels);
		}
		catch (error:Dynamic)
		{
			if (!wasVisible) source.visible = false;
			context.close();
			throw error;
		}
		if (!wasVisible) source.visible = false;
		context.close();
		writePixels(destination, pixels);
		return true;
	}

	public static function canDrawStage(stage:Stage):Bool
	{
		return inspect(stage, true, true) != DRAW_UNSUPPORTED;
	}

	public static function drawStage(context:CairoImageContext, renderer:CairoRenderer, stage:Stage):Void
	{
		context.identityMatrix();
		context.resetClip();
		context.newPath();
		final color = stage.color;
		context.setOperator(1); // CAIRO_OPERATOR_SOURCE
		context.setSourceRGB((color >>> 16 & 0xFF) / 255, (color >>> 8 & 0xFF) / 255, (color & 0xFF) / 255);
		context.paint();
		context.setOperator(2); // CAIRO_OPERATOR_OVER
		renderer.__blendMode = NORMAL;

		final matrix = stage.__getRenderTransform();
		final draw = new FlightCairoBitmapDraw(context, null, stage, matrix, @:privateAccess stage.__displayMatrix, null,
			stage.quality != StageQuality.LOW, renderer);
		renderer.__stage = stage;
		renderer.__pixelRatio = stage.window.scale;
		context.save();
		try
		{
			draw.drawNode(stage, matrix, 1, NORMAL);
		}
		catch (error:Dynamic)
		{
			context.restore();
			throw error;
		}
		context.restore();
	}

	private function drawWithColorTransform(source:DisplayObject, colorTransform:ColorTransform):Void
	{
		final bounds = new Rectangle();
		source.__getBounds(bounds, new Matrix());
		if (bounds.isEmpty()) return;
		final copy = new BitmapData(Math.ceil(bounds.width), Math.ceil(bounds.height), true, 0);
		try
		{
			copy.draw(source, new Matrix(1, 0, 0, 1, -bounds.x, -bounds.y));
			transformColors(copy, colorTransform);
			final placement = new Matrix(1, 0, 0, 1, bounds.x, bounds.y);
			placement.concat(rootMatrix);
			renderer.__setBlendMode(NORMAL);
			renderer.applyMatrix(placement);
			drawImage(copy, 1, renderer.__allowSmoothing);
		}
		catch (error:Dynamic)
		{
			copy.dispose();
			throw error;
		}
		copy.dispose();
	}

	private static function transformColors(bitmap:BitmapData, transform:ColorTransform):Void
	{
		final red = colorTable(transform.redMultiplier, transform.redOffset);
		final green = colorTable(transform.greenMultiplier, transform.greenOffset);
		final blue = colorTable(transform.blueMultiplier, transform.blueOffset);
		final alpha = colorTable(transform.alphaMultiplier, transform.alphaOffset);
		alpha[0] = 0;
		for (y in 0...bitmap.height)
		{
			for (x in 0...bitmap.width)
			{
				final source = bitmap.getPixel32(x, y);
				final opacity = alpha[source >>> 24];
				final r = premultiplyColor(red[(source >>> 16) & 0xFF], opacity);
				final g = premultiplyColor(green[(source >>> 8) & 0xFF], opacity);
				final b = premultiplyColor(blue[source & 0xFF], opacity);
				BitmapStorage.write(bitmap.__bitmap, x, y, (r << 24) | (g << 16) | (b << 8) | opacity);
			}
		}
	}

	private static inline function premultiplyColor(channel:Int, alpha:Int):Int
	{
		// Lime's native color transform quantizes the premultiplied result on the (alpha + 1) boundary.
		return Std.int((channel * (alpha + 1) - 1) / 255);
	}

	private static function colorTable(multiplier:Float, offset:Float):Array<Int>
	{
		final singleMultiplier = FPHelper.i32ToFloat(FPHelper.floatToI32(multiplier));
		final singleOffset = FPHelper.i32ToFloat(FPHelper.floatToI32(offset / 255)) * 255;
		return [for (i in 0...256) Math.floor(Math.max(0, Math.min(255, i * singleMultiplier + singleOffset)))];
	}

	private static inline var DRAW_UNSUPPORTED = -1;
	private static inline var DRAW_WITHOUT_EVENTS = 0;
	private static inline var DRAW_EVENTS = 1;

	private static function inspect(source:DisplayObject, root:Bool, stageFrame:Bool = false):Int
	{
		if (!root && (!source.visible || source.alpha <= 0 || source.__isMask)) return DRAW_WITHOUT_EVENTS;
		if (stageFrame && (source.shader != null || source.opaqueBackground != null)) return DRAW_UNSUPPORTED;
		if (#if !openfl_flight_desktop_graphics_raster
			source.__graphics != null ||
			#end
			source.cacheAsBitmap
			|| !(source is Bitmap || source is DisplayObjectContainer || source is Shape))
			return DRAW_UNSUPPORTED;
		var state = source.hasEventListener(RenderEvent.RENDER_CAIRO) ? DRAW_EVENTS : DRAW_WITHOUT_EVENTS;
		if (source.__children != null)
		{
			for (child in source.__children)
			{
				final childState = inspect(child, false, stageFrame);
				if (childState == DRAW_UNSUPPORTED) return DRAW_UNSUPPORTED;
				if (childState == DRAW_EVENTS) state = DRAW_EVENTS;
			}
		}
		return state;
	}

	private function drawNode(source:DisplayObject, matrix:Matrix, alpha:Float, inheritedBlend:BlendMode):Void
	{
		final blend = source.blendMode == NORMAL ? inheritedBlend : source.blendMode;
		final scrollRect = source.__scrollRect;
		final mask = source.__mask;
		final maskMatrix = mask == null ? null : getMaskMatrix(mask);
		#if openfl_flight_desktop_graphics_raster
		if (source.__graphics != null && source.__graphics.__visible)
		{
			renderer.__setBlendMode(blend);
			pushClips(scrollRect, matrix, mask, maskMatrix);
			drawGraphics(source.__graphics, matrix, alpha);
			popClips(scrollRect, mask);
		}
		#end
		if (source is Bitmap)
		{
			final bitmap:Bitmap = cast source;
			if (bitmap.bitmapData != null && bitmap.bitmapData.__bitmap != null && bitmap.bitmapData.width > 0 && bitmap.bitmapData.height > 0)
			{
				renderer.__setBlendMode(blend);
				pushClips(scrollRect, matrix, mask, maskMatrix);
				renderer.applyMatrix(matrix);
				drawImage(bitmap.bitmapData, alpha, renderer.__allowSmoothing && bitmap.smoothing);
				popClips(scrollRect, mask);
				renderer.__setBlendMode(NORMAL);
			}
		}
		if (source.hasEventListener(RenderEvent.RENDER_CAIRO))
		{
			renderer.__setBlendMode(blend);
			pushClips(scrollRect, matrix, mask, maskMatrix);
			renderer.__renderEvent(source, matrix);
			popClips(scrollRect, mask);
		}
		if (source.__children != null)
		{
			pushClips(scrollRect, matrix, mask, maskMatrix);
			for (child in source.__children)
			{
				if (!child.visible || child.alpha <= 0 || child.__isMask) continue;
				final childMatrix = child.__transform.clone();
				childMatrix.concat(matrix);
				scrollTransform(childMatrix, child.__scrollRect);
				drawNode(child, childMatrix, alpha * child.alpha, blend);
			}
			popClips(scrollRect, mask);
		}
	}

	private function getMaskMatrix(mask:DisplayObject):Matrix
	{
		if (mask == rootSource) return rootMatrix;
		if (mask.stage != null) return mask.__getRenderTransform();

		final local = mask.__transform.clone();
		scrollTransform(local, mask.__scrollRect);
		final matrix = local.clone();
		var ancestor:DisplayObject = mask.parent;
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

	private static function scrollTransform(matrix:Matrix, scrollRect:Rectangle):Void
	{
		if (scrollRect != null) matrix.__translateTransformed(-scrollRect.x, -scrollRect.y);
	}

	private function pushClips(scrollRect:Rectangle, matrix:Matrix, mask:DisplayObject, maskMatrix:Matrix):Void
	{
		if (scrollRect != null)
		{
			context.save();
			renderer.applyMatrix(matrix);
			context.newPath();
			context.rectangle(scrollRect.x, scrollRect.y, scrollRect.width, scrollRect.height);
			context.clip();
		}
		if (mask != null)
		{
			context.save();
			renderer.applyMatrix(maskMatrix);
			context.newPath();
			FlightCairoMask.append(context, mask);
			context.clip();
		}
	}

	private function popClips(scrollRect:Rectangle, mask:DisplayObject):Void
	{
		if (mask != null) context.restore();
		if (scrollRect != null) context.restore();
	}

	#if openfl_flight_desktop_graphics_raster
	private function drawGraphics(graphics:Graphics, matrix:Matrix, alpha:Float):Void
	{
		graphics.__syncScale9();
		final bounds = new Rectangle();
		graphics.__getBounds(bounds, new Matrix());
		if (bounds.isEmpty()) return;
		final scaled = graphics.__scale9Root;
		// A negative scale can leave the artwork hidden.
		if (scaled == null && graphics.__scale9Source != null) return;
		final transform = matrix.clone();
		var left = 0;
		var top = 0;
		var width = context.width;
		var height = context.height;
		var clip:Rectangle = null;
		if (scaled != null)
		{
			final local = flight.Node.getNodeLocalMatrix(scaled);
			transform.setTo(local.a, local.b, local.c, local.d, local.tx, local.ty);
			flight.Geometry.freeMatrix(local);
			transform.concat(matrix);
			final nativeBounds = flight.Geometry.createRectangle(0, 0, 0, 0);
			flight.Node.computeNodeRootLocalBoundsRectangle(nativeBounds, scaled);
			bounds.setTo(nativeBounds.x, nativeBounds.y, nativeBounds.width, nativeBounds.height);
			final nativeClip:flight.ClipRegion = cast scaled.node2dClip;
			if (nativeClip != null)
			{
				flight.Clip.getClipRegionBounds(nativeBounds, nativeClip);
				clip = new Rectangle(nativeBounds.x, nativeBounds.y, nativeBounds.width, nativeBounds.height);
				flight.Clip.freeClipRegionRef(nativeClip);
				bounds.copyFrom(bounds.intersection(clip));
			}
			flight.Geometry.freeRectangle(nativeBounds);
		}
		transform.concat(renderer.__worldTransform);
		var rasterTransform = transform;
		if (scaled != null)
		{
			// Match Flight's pixel-aligned origin for the mapped geometry.
			final device = DisplayObject.__transformRectangle(bounds, transform).intersection(new Rectangle(0, 0, width, height));
			if (device.isEmpty()) return;
			left = Math.floor(device.x);
			top = Math.floor(device.y);
			width = Math.ceil(device.right) - left;
			height = Math.ceil(device.bottom) - top;
			rasterTransform = transform.clone();
			rasterTransform.translate(-left, -top);
		}
		final pixels = Bytes.alloc(width * height * 4);
		for (index in 0...graphics.__shapeOwners.length)
		{
			final shape = scaled == null ? graphics.__shapeOwners[index].node : flight.Node.getNodeChildAt(scaled, index);
			final drawn = FlightDesktopGraphics.rasterize(shape, pixels, width, height, rasterTransform);
			if (scaled != null) flight.FlightNode.freeNullable(shape);
			if (!drawn) throw new haxe.Exception("Flight could not rasterize the Graphics into a Cairo image.");
		}
		context.save();
		if (clip != null)
		{
			context.setMatrix(transform.a, transform.b, transform.c, transform.d, transform.tx, transform.ty);
			context.newPath();
			context.rectangle(clip.x, clip.y, clip.width, clip.height);
			context.clip();
		}
		context.identityMatrix();
		context.translate(left, top);
		try paintPixels(pixels, width, height, alpha, false) catch (error:Dynamic)
		{
			context.restore();
			throw error;
		}
		context.restore();
		renderer.applyMatrix(matrix);
	}
	#end

	private function drawImage(bitmap:BitmapData, alpha:Float, smoothing:Bool):Void
	{
		final pixels = bitmap == bitmapTarget ? Bytes.alloc(bitmap.width * bitmap.height * 4) : readPixels(bitmap);
		if (bitmap == bitmapTarget) context.copyPixels(pixels);
		paintPixels(pixels, bitmap.width, bitmap.height, alpha, smoothing);
	}

	private function paintPixels(pixels:Bytes, width:Int, height:Int, alpha:Float, smoothing:Bool):Void
	{
		final image = new CairoImageContext(width, height);
		try
		{
			image.replacePixels(pixels);
			context.paintImage(image, alpha, smoothing);
		}
		catch (error:Dynamic)
		{
			image.close();
			throw error;
		}
		image.close();
	}

	private static function readPixels(bitmap:BitmapData):Bytes
	{
		final pixels = Bytes.alloc(bitmap.width * bitmap.height * 4);
		var offset = 0;
		for (y in 0...bitmap.height)
		{
			for (x in 0...bitmap.width)
			{
				final rgba = BitmapStorage.read(bitmap.__bitmap, x, y);
				pixels.set(offset++, rgba >>> 24);
				pixels.set(offset++, rgba >>> 16 & 0xFF);
				pixels.set(offset++, rgba >>> 8 & 0xFF);
				pixels.set(offset++, rgba & 0xFF);
			}
		}
		return pixels;
	}

	private static function writePixels(bitmap:BitmapData, pixels:Bytes):Void
	{
		final target = bitmap.__bitmap;
		if (target == null) return;
		var offset = 0;
		for (y in 0...bitmap.height)
		{
			for (x in 0...bitmap.width)
			{
				final rgba = (pixels.get(offset) << 24) | (pixels.get(offset + 1) << 16) | (pixels.get(offset + 2) << 8)
					| pixels.get(offset + 3);
				if (rgba != BitmapStorage.read(target, x, y)) BitmapStorage.write(target, x, y, rgba);
				offset += 4;
			}
		}
	}
}
#end
