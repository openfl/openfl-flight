package openfl.display._internal;

#if openfl_flight_web
import flight.esm.Clip;
import flight.esm.Node;
import flight.esm.Path;
import flight.esm.Texture;
import flight.esm.types.clip.Types.ClipRegion;
import flight.esm.types.texture_contract.Types.Sampler;
import flight.esm.types.texture_contract.Types.Texture2D;
import openfl.display.Bitmap;
import openfl.display.DisplayObject;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

private typedef CaptureClip =
{
	final node:DisplayNode;
	final original:ClipRegion;
	final replacement:ClipRegion;
}

/** Applies software masks and bitmap sampling for a browser capture. **/
@:noCompletion
@:access(openfl.display.Bitmap)
@:access(openfl.display.DisplayObject)
@:access(openfl.display.Graphics)
@:access(openfl.text.TextField)
class FlightWebCaptureState
{
	private final clips = new Array<CaptureClip>();
	private final hidden = new Array<{node:DisplayNode, visible:Bool}>();
	private final samplers = new Array<{texture:Texture2D, sampler:Sampler}>();
	private final smoothing:Bool;

	public function new(root:DisplayObject, smoothing:Bool)
	{
		this.smoothing = smoothing;
		try visit(root, true)
		catch (error:Dynamic)
		{
			restore();
			throw error;
		}
	}

	public static function updateStage(source:DisplayObject):Void
	{
		if (source.__isMask) return;
		if (source.__mask != null)
		{
			final replacement = createMaskClip(source);
			final current = source.__flightNode.clip;
			if (current != null && replacement != null && Clip.equalsClipRegion(current, replacement)) Clip.releaseClipRegion(replacement);
			else if (current != replacement) source.__setFlightWebClip(replacement);
		}
		if (source.__children != null)
			for (child in source.__children) updateStage(child);
	}

	private function visit(source:DisplayObject, root:Bool):Void
	{
		final node = source.__flightNode;
		if (!root && source.__isMask)
		{
			hidden.push({node: node, visible: node.visible});
			node.visible = false;
			Node.invalidateNodeAppearance(node);
			return;
		}
		source.__graphics?.__syncScale9();
		if (source is openfl.text.TextField) (cast source : openfl.text.TextField).__syncFlightTextOffset();
		if (source.__mask != null)
		{
			final replacement = createMaskClip(source);
			clips.push({node: node, original: node.clip, replacement: replacement});
			node.clip = replacement;
			Node.invalidateNodeAppearance(node);
		}
		if (source is Bitmap)
		{
			final bitmap:Bitmap = cast source;
			final texture = bitmap.__flightTexture;
			final smooth = smoothing && bitmap.smoothing;
			if (texture != null && (texture.sampler.magFilter == "linear") != smooth)
			{
				samplers.push({texture: texture, sampler: texture.sampler});
				texture.sampler = smooth ? openfl.display._internal.FlightWebSampler.smooth() : Texture.createPixelArtSampler();
			}
		}
		if (source.__children != null)
			for (child in source.__children) visit(child, false);
	}

	public function restore():Void
	{
		for (saved in samplers) saved.texture.sampler = saved.sampler;
		samplers.resize(0);
		for (saved in hidden)
		{
			saved.node.visible = saved.visible;
			Node.invalidateNodeAppearance(saved.node);
		}
		for (clip in clips)
		{
			if (clip.node.clip == clip.replacement)
			{
				clip.node.clip = clip.original;
				if (clip.replacement != null) Clip.releaseClipRegion(clip.replacement);
				Node.invalidateNodeAppearance(clip.node);
			}
			else if (clip.original != null && clip.node.clip != clip.original)
			{
				Clip.releaseClipRegion(clip.original);
			}
		}
		hidden.resize(0);
		clips.resize(0);
	}

	private static function createMaskClip(source:DisplayObject):ClipRegion
	{
		final mask = source.__mask;
		// An alpha mask is applied when the cache is composited; only the scroll rectangle clips.
		if (FlightWebBitmapCaches.alphaMaskOf(source) != null)
			return source.__scrollRect == null ? null : Clip.createClipRegionFromRectangle(cast source.__scrollRect);
		final target = mask.parent == null ? new Matrix() : source.__getRenderTransform();
		target.invert();
		final contours = new Array<Array<Float>>();
		// Flash places each mask node under its own transform chain. OpenFL
		// 9.5.2's Canvas capture appends the subtree under the root's transform.
		collect(mask, target, contours);
		if (source.__scrollRect != null)
		{
			final scroll = source.__scrollRect;
			for (index in 0...contours.length) contours[index] = intersect(contours[index], scroll);
		}
		final filled = contours.filter(polygon -> polygon.length >= 6);
		return filled.length == 0
			? Clip.createClipRegionFromRectangle(cast new Rectangle())
			: Clip.createClipRegionFromContours(filled, "nonZero");
	}

	private static function collect(mask:DisplayObject, target:Matrix, out:Array<Array<Float>>):Void
	{
		if (mask.__graphics != null || !mask.__localBounds.isEmpty())
		{
			final matrix = mask.__getRenderTransform();
			matrix.concat(target);
			final path = Path.createPath();
			if (mask.__graphics != null) Path.transformPath(mask.__graphics.__flightPath, cast matrix, path);
			else
			{
				final bounds = mask.__localBounds;
				final rectangle = Path.createPath();
				Path.appendPathRectangle(rectangle, bounds.x, bounds.y, bounds.width, bounds.height);
				Path.transformPath(rectangle, cast matrix, path);
			}
			for (contour in Path.flattenPath(path)) out.push(contour);
		}
		if (mask.__children != null)
			for (child in mask.__children) collect(child, target, out);
	}

	private static function intersect(polygon:Array<Float>, rect:Rectangle):Array<Float>
	{
		var contour = polygon;
		for (edge in 0...4)
		{
			if (contour.length == 0) break;
			final axis = edge % 2;
			final low = edge < 2;
			final limit = axis == 0 ? (low ? rect.left : rect.right) : (low ? rect.top : rect.bottom);
			final next:Array<Float> = [];
			var x = contour[contour.length - 2];
			var y = contour[contour.length - 1];
			var distance = low ? (axis == 0 ? x : y) - limit : limit - (axis == 0 ? x : y);
			for (index in 0...(contour.length >> 1))
			{
				final xNext = contour[index * 2];
				final yNext = contour[index * 2 + 1];
				final value = axis == 0 ? xNext : yNext;
				final distanceNext = low ? value - limit : limit - value;
				if ((distance >= 0) != (distanceNext >= 0))
				{
					final t = distance / (distance - distanceNext);
					next.push(x + (xNext - x) * t);
					next.push(y + (yNext - y) * t);
				}
				if (distanceNext >= 0)
				{
					next.push(xNext);
					next.push(yNext);
				}
				x = xNext;
				y = yNext;
				distance = distanceNext;
			}
			contour = next;
		}
		return contour;
	}
}
#end
