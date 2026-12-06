package openfl.display._internal;

#if (openfl_flight_native_host && (hl || cpp))
import flighthost.CairoImageContext;
import openfl.display.Bitmap;
import openfl.display.DisplayObject;
import openfl.display.DisplayObjectContainer;
import openfl.display.Graphics;
import openfl.display.GraphicsPath;
import openfl.display.GraphicsPathCommand;
import openfl.display.Shape;
import openfl.display.SimpleButton;
import openfl.text.StaticText;
import openfl.text.TextField;

/** Appends the OpenFL software mask geometry to the current Cairo path. **/
@:noCompletion
@:access(openfl.display.DisplayObject)
@:access(openfl.display.Graphics)
@:access(openfl.display.GraphicsPath)
@:access(openfl.display.SimpleButton)
class FlightCairoMask
{
	public static function append(context:CairoImageContext, source:DisplayObject):Void
	{
		if (source == null) return;
		if (source is Bitmap)
		{
			context.rectangle(0, 0, source.width, source.height);
		}
		else if (source is SimpleButton)
		{
			append(context, (cast source : SimpleButton).__currentState);
		}
		else if (source is Shape || source is DisplayObjectContainer || source is StaticText || source is TextField)
		{
			if (source.__graphics != null) appendGraphics(context, source.__graphics);
			if (source.__children != null)
				for (child in source.__children) append(context, child);
		}
	}

	private static function appendGraphics(context:CairoImageContext, graphics:Graphics):Void
	{
		for (command in graphics.__records)
		{
			final values = command.values;
			switch (command.name)
			{
				case "moveTo": context.moveTo(values[0], values[1]);
				case "lineTo": context.lineTo(values[0], values[1]);
				case "curveTo": context.quadraticTo(values[0], values[1], values[2], values[3]);
				case "cubicCurveTo": context.curveTo(values[0], values[1], values[2], values[3], values[4], values[5]);
				case "drawRect": context.rectangle(values[0], values[1], values[2], values[3]);
				case "drawCircle": context.arc(values[0], values[1], values[2], 0, Math.PI * 2);
				case "drawEllipse": appendEllipse(context, values[0], values[1], values[2], values[3]);
				case "drawRoundRect":
					final path = new GraphicsPath();
					path.__drawRoundRect(values[0], values[1], values[2], values[3], values[4], values[5]);
					appendRoundedPath(context, path);
				case "drawRoundRectComplex":
					appendComplexRectangle(context, values[0], values[1], values[2], values[3], values[4], values[5], values[6], values[7]);
				default:
			}
		}
	}

	private static function appendRoundedPath(context:CairoImageContext, path:GraphicsPath):Void
	{
		var offset = 0;
		for (command in path.commands)
		{
			switch (command)
			{
				case GraphicsPathCommand.MOVE_TO:
					context.moveTo(path.data[offset], path.data[offset + 1]);
					offset += 2;
				case GraphicsPathCommand.LINE_TO:
					context.lineTo(path.data[offset], path.data[offset + 1]);
					offset += 2;
				case GraphicsPathCommand.CURVE_TO:
					context.quadraticTo(path.data[offset], path.data[offset + 1], path.data[offset + 2], path.data[offset + 3]);
					offset += 4;
				default:
			}
		}
	}

	private static function appendEllipse(context:CairoImageContext, x:Float, y:Float, width:Float, height:Float):Void
	{
		final kappa = 0.5522848;
		final centerX = x + width / 2;
		final centerY = y + height / 2;
		final offsetX = width / 2 * kappa;
		final offsetY = height / 2 * kappa;
		final right = x + width;
		final bottom = y + height;
		context.moveTo(x, centerY);
		context.curveTo(x, centerY - offsetY, centerX - offsetX, y, centerX, y);
		context.curveTo(centerX + offsetX, y, right, centerY - offsetY, right, centerY);
		context.curveTo(right, centerY + offsetY, centerX + offsetX, bottom, centerX, bottom);
		context.curveTo(centerX - offsetX, bottom, x, centerY + offsetY, x, centerY);
	}

	private static function appendComplexRectangle(context:CairoImageContext, x:Float, y:Float, width:Float, height:Float,
			topLeft:Float, topRight:Float, bottomLeft:Float, bottomRight:Float):Void
	{
		if (width <= 0 || height <= 0) return;
		final right = x + width;
		final bottom = y + height;
		final maxRadius = Math.min(width, height) * 2;
		topLeft = Math.min(topLeft, maxRadius);
		topRight = Math.min(topRight, maxRadius);
		bottomLeft = Math.min(bottomLeft, maxRadius);
		bottomRight = Math.min(bottomRight, maxRadius);
		context.moveTo(right, bottom - bottomRight);
		appendCorner(context, right, bottom, bottomRight, 0, -1, -1, 0);
		context.lineTo(x + bottomLeft, bottom);
		appendCorner(context, x, bottom, bottomLeft, 1, 0, 0, -1);
		context.lineTo(x, y + topLeft);
		appendCorner(context, x, y, topLeft, 0, 1, 1, 0);
		context.lineTo(right - topRight, y);
		appendCorner(context, right, y, topRight, -1, 0, 0, 1);
		context.lineTo(right, bottom - bottomRight);
	}

	private static function appendCorner(context:CairoImageContext, x:Float, y:Float, radius:Float,
			fromX:Int, fromY:Int, toX:Int, toY:Int):Void
	{
		final anchor = radius * (1 - Math.sin(Math.PI / 4));
		final control = radius * (1 - Math.tan(Math.PI / 8));
		context.quadraticTo(x + fromX * control, y + fromY * control, x + (fromX + toX) * anchor, y + (fromY + toY) * anchor);
		context.quadraticTo(x + toX * control, y + toY * control, x + toX * radius, y + toY * radius);
	}
}
#end
