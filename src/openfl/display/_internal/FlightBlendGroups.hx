package openfl.display._internal;

#if (openfl_flight_web || openfl_flight_native_host)
import openfl.display.BlendMode;
import openfl.display.Bitmap;
import openfl.display.DisplayObject;
import openfl.display.Graphics;
import openfl.events.RenderEvent;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

@:noCompletion
@:access(openfl.display.DisplayObject)
@:access(openfl.display.Graphics)
@:access(openfl.display.Stage)
@:access(openfl.geom.Rectangle)
class FlightBlendGroups
{
	public static function required(source:DisplayObject):Bool
	{
		if (backdropMode(source.blendMode) != null) return true;
		return switch (source.blendMode)
		{
			case ALPHA, ERASE: true;
			case LAYER: source.alpha < 1 || hasLayerMask(source);
			case ADD, MULTIPLY, SCREEN, SUBTRACT:
				final transform = source.__getRenderTransform();
				if (source.stage != null) transform.concat(source.stage.__displayMatrix);
				needsIsolation(source, source, transform, new Rectangle());
			default: false;
		};
	}

	public static function layerMask(mode:BlendMode):Bool return mode == BlendMode.ALPHA || mode == BlendMode.ERASE;

	private static function hasLayerMask(source:DisplayObject):Bool
	{
		if (source.__children == null) return false;
		for (child in source.__children)
			if (child.visible && !child.__isMask && (layerMask(child.blendMode) || (child.blendMode != BlendMode.LAYER && hasLayerMask(child)))) return true;
		return false;
	}

	public static function backdropMode(mode:BlendMode):String
	{
		return switch (mode)
		{
			case DARKEN: "Darken";
			case DIFFERENCE: "Difference";
			case HARDLIGHT: "HardLight";
			case INVERT: "Invert";
			case LIGHTEN: "Lighten";
			case OVERLAY: "Overlay";
			default: null;
		};
	}

	private static function needsIsolation(root:DisplayObject, source:DisplayObject, matrix:Matrix, occupied:Rectangle):Bool
	{
		if (!source.visible || source.__isMask || source.scaleX == 0 || source.scaleY == 0) return false;
		if (source != root && (source.blendMode != BlendMode.NORMAL || source.cacheAsBitmap)) return true;
		if (source.hasEventListener(RenderEvent.RENDER_OPENGL)) return true;

		final bounds = new Rectangle();
		if (source.__children == null)
		{
			source.__getBounds(bounds, matrix);
		}
		else if (source.__graphics != null)
		{
			source.__graphics.__getBounds(bounds, matrix);
		}
		if (!bounds.isEmpty())
		{
			if (source.__graphics != null ? !singlePaint(source.__graphics) : !(source is Bitmap)) return true;
			final x = Math.floor(bounds.x);
			final y = Math.floor(bounds.y);
			bounds.setTo(x, y, Math.ceil(bounds.right) - x, Math.ceil(bounds.bottom) - y);
			if (occupied.intersects(bounds)) return true;
			if (occupied.isEmpty()) occupied.copyFrom(bounds);
			else occupied.__expand(bounds.x, bounds.y, bounds.width, bounds.height);
		}
		if (source.__children != null)
		{
			for (child in source.__children)
			{
				final local = child.__transform.clone();
				local.concat(matrix);
				if (needsIsolation(root, child, local, occupied)) return true;
			}
		}
		return false;
	}

	private static function singlePaint(graphics:Graphics):Bool
	{
		if (graphics.__segmentRoot != null || graphics.__scale9Root != null) return false;
		final commands = graphics.__records;
		final first = #if (js && html5) 1 #else 0 #end;
		final count = commands.length - first;
		if (count != 2 && (count != 3 || commands[first + 2].name != "endFill")) return false;
		final fill = commands[first].name;
		if (fill != "beginFill" && fill != "beginBitmapFill" && fill != "beginGradientFill") return false;
		return switch (commands[first + 1].name)
		{
			case "drawRect", "drawRoundRect", "drawCircle", "drawEllipse": true;
			default: false;
		};
	}
}
#end
