package openfl.display._internal;

#if openfl_flight_web
import flight.esm.Geometry;
import flight.esm.Scene2DCanvas;
import flight.esm.scene2d_canvas.Contract as Canvas;
import flight.esm.surface.Contract as Surface;
import flight.esm.types.geometry.Types.Matrix;
import flight.esm.types.scene2d_canvas_contract.Types.CanvasShapeCommand;
import flight.esm.types.scene2d_canvas_contract.Types.CanvasShapeDrawState;
import js.html.CanvasPattern;
import js.html.CanvasRenderingContext2D;
import js.lib.Map;

/** Supplies the OpenFL paint commands to each Flight Canvas shape rasterizer. **/
@:noCompletion
class FlightWebCanvasCommands
{
	public static function table():Map<String, CanvasShapeCommand<String>>
	{
		final commands = Scene2DCanvas.canvasShapeCommandTable();
		for (command in [Canvas.canvasBeginGradientFill, Canvas.canvasLineGradientStyle])
		{
			commands.set(command.key, {
				key: command.key, fillBounds: command.fillBounds, strokeBounds: command.strokeBounds,
				draw: (context, state, buffer, index) -> drawGradient(command, context, state, buffer, Std.int(index))
			});
		}
		return commands;
	}

	private static function drawGradient(command:CanvasShapeCommand<String>, context:CanvasRenderingContext2D, state:CanvasShapeDrawState,
			buffer:Array<Dynamic>, index:Int):Void
	{
		final matrix:Matrix = buffer[index + 4];
		final paint:String = matrix == null ? null : Reflect.field(matrix, "openflScale9Spread");
		if (paint == null)
		{
			command.draw(context, state, buffer, index);
			return;
		}
		final stroke = paint == "stroke";
		if (!stroke && state.hasPendingPath && (state.hasFill || state.hasStroke)) state.flush();
		final pattern = mappedLinearPattern(context, state, matrix, buffer[index + 1], buffer[index + 2], buffer[index + 3],
			buffer[index + 5] == "reflect", stroke);
		if (stroke)
		{
			if (pattern != null)
			{
				state.strokeStyle = pattern;
				state.hasStroke = true;
			}
		}
		else
		{
			state.hasFill = pattern != null;
			state.fillStyle = pattern == null ? "" : cast pattern;
			state.fillMatrix = null;
			state.fillMatrixInverse = null;
			state.bitmapSrc = null;
		}
	}

	private static function mappedLinearPattern(context:CanvasRenderingContext2D, state:CanvasShapeDrawState, matrix:Matrix,
			colors:Array<Float>, alphas:Array<Float>, ratios:Array<Float>, reflect:Bool, stroke:Bool):CanvasPattern
	{
		final determinant = matrix.a * matrix.d - matrix.b * matrix.c;
		if (determinant == 0) return null;
		final surface = Canvas.acquireCanvasTextureResolverSurface(state.canvasTextureResolvers, context.canvas.width, context.canvas.height);
		if (surface == null) return null;
		final tile:js.html.CanvasElement = Surface.getSurfaceHandle(surface);
		final tileContext = surface.context;
		final steps = 25;
		final step = 1 / steps;
		final half = 819.2;
		final extent = determinant / (matrix.c * matrix.c + matrix.d * matrix.d) * steps;
		final paintMatrix = Geometry.createMatrix(matrix.d * extent, -matrix.c * extent, 0, 1, matrix.tx, matrix.ty);
		final tiledColors:Array<Float> = [];
		final tiledAlphas:Array<Float> = [];
		final tiledRatios:Array<Float> = [];
		function addStop(index:Int, ratio:Float):Void
		{
			tiledColors.push(colors[index]);
			tiledAlphas.push(alphas[index]);
			tiledRatios.push(Math.max(0, Math.min(1, ratio)) * 255);
		}
		var position = 0.0;
		while (position < 1)
		{
			for (index in 0...colors.length)
			{
				final ratio = position + ratios[index] / 255 * step;
				addStop(index, reflect ? ratio : Math.min(0.999, ratio));
			}
			if (reflect)
			{
				position += step;
				var index = colors.length;
				while (index > 0)
				{
					--index;
					addStop(index, position + (1 - ratios[index] / 255) * step);
				}
			}
			else
			{
				final seam = Math.min(1, position + 0.001);
				addStop(colors.length - 1, seam - 0.001);
				addStop(0, seam);
			}
			position += step;
		}
		tileContext.fillStyle = Canvas.createGradientPattern(tileContext, state.canvasTextureResolvers, "linear", tiledColors, tiledAlphas,
			tiledRatios, paintMatrix, "pad", "rgb", 0);
		tileContext.fillRect(0, 0, tile.width, tile.height);
		final pattern = context.createPattern(tile, "no-repeat");
		context.imageSmoothingEnabled = true;
		if (pattern != null && !stroke)
		{
			final cosine = Math.cos(Math.atan2(matrix.c, matrix.a));
			pattern.setTransform(cast {e: matrix.tx - matrix.a / cosine * half, f: matrix.ty - matrix.d / cosine * half});
		}
		return pattern;
	}
}
#end
