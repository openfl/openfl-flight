package openfl.display._internal;

#if (openfl_flight_native_host && (hl || cpp))
import lime._internal.flight.CairoImageContext;
import openfl.display.Bitmap;
import openfl.display.DisplayObject;
import openfl.display.DisplayObjectContainer;
import openfl.display.Graphics;
import openfl.display.GraphicsPath;
import openfl.display.GraphicsPathCommand;
import openfl.display.Shape;
import openfl.display.SimpleButton;
import openfl.geom.Matrix;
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

	/**
		Appends the mask the way Flash places it: every child by its own transform, and a Bitmap as
		its bitmap's rectangle. `place` sets the current matrix before each part's geometry.
	**/
	public static function appendPlaced(context:CairoImageContext, source:DisplayObject, matrix:Matrix, place:Matrix->Void):Void
	{
		if (source == null) return;
		if (source is Bitmap)
		{
			final data = (cast source : Bitmap).bitmapData;
			if (data == null) return;
			place(matrix);
			context.rectangle(0, 0, data.width, data.height);
		}
		else if (source is SimpleButton)
		{
			final state = (cast source : SimpleButton).__currentState;
			if (state != null) appendPlaced(context, state, placed(state, matrix), place);
		}
		else if (source is Shape || source is DisplayObjectContainer || source is StaticText || source is TextField)
		{
			if (source.__graphics != null)
			{
				place(matrix);
				appendGraphics(context, source.__graphics);
			}
			if (source.__children != null)
				for (child in source.__children) appendPlaced(context, child, placed(child, matrix), place);
		}
	}

	private static function placed(child:DisplayObject, matrix:Matrix):Matrix
	{
		final result = child.__transform.clone();
		result.concat(matrix);
		return result;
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
}
#end
