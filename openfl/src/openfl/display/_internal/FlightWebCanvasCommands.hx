package openfl.display._internal;

#if openfl_flight_web
import flight.esm.Geometry;
import flight.esm.Scene2DCanvas;
import flight.esm.scene2d_canvas.Contract as Canvas;
import flight.esm.surface.Contract as Surface;
import flight.esm.types.geometry.Types.Matrix;
import flight.esm.types.scene2d_canvas_contract.Types.CanvasShapeCommand;
import flight.esm.types.scene2d_canvas_contract.Types.CanvasShapeDrawState;
import flight.esm.types.shape.Types.ShapeBoundsContext;
import flight.esm.types.shape.Types.ShapeCommandArgumentCursor;
import js.html.CanvasPattern;
import js.html.CanvasRenderingContext2D;
import js.html.Path2D;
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
		commands.set("drawPath", {
			key: "drawPath", fillBounds: Canvas.canvasDrawPath.fillBounds, strokeBounds: Canvas.canvasDrawPath.strokeBounds,
			draw: (context, state, buffer, index) -> drawPath(context, state, buffer, Std.int(index))
		});
		commands.set("lineTextureStyle", {
			key: "lineTextureStyle", fillBounds: null, strokeBounds: null,
			draw: (context, state, buffer, index) -> strokeTexture(context, state, buffer, Std.int(index))
		});
		commands.set("drawTriangles", {
			key: "drawTriangles", fillBounds: triangleBounds, strokeBounds: null,
			draw: (context, state, buffer, index) -> drawTriangles(context, state, buffer, Std.int(index))
		});
		return commands;
	}

	public static function triangleBounds(context:ShapeBoundsContext, cursor:ShapeCommandArgumentCursor):Void
	{
		final vertices:Array<Float> = cursor.getArgument(0);
		for (index in 0...Std.int(vertices.length / 2))
			context.expandPoint(vertices[index * 2], vertices[index * 2 + 1]);
	}

	private static function drawPath(context:CanvasRenderingContext2D, state:CanvasShapeDrawState, buffer:Array<Dynamic>, index:Int):Void
	{
		if (buffer[index - 1] != 4 || state.bitmapSrc == null)
		{
			Canvas.canvasDrawPath.draw(context, state, buffer, index);
			return;
		}
		if (state.hasPendingPath) state.flush();
		final quad:Array<Float> = buffer[index + 3];
		final width = quad[2];
		final height = quad[3];
		context.save();
		context.transform(quad[4], quad[5], quad[6], quad[7], quad[8], quad[9]);
		context.drawImage(state.bitmapSrc, quad[0], quad[1], width, height, 0, 0, width, height);
		context.restore();
	}

	private static function strokeTexture(context:CanvasRenderingContext2D, state:CanvasShapeDrawState, buffer:Array<Dynamic>, index:Int):Void
	{
		if (state.hasPendingPath && (state.hasFill || state.hasStroke))
		{
			final x = state.currentX;
			final y = state.currentY;
			final hasCurrentPoint = state.hasCurrentPoint;
			state.flush();
			if (hasCurrentPoint)
			{
				context.moveTo(x, y);
				state.currentX = state.subpathStartX = x;
				state.currentY = state.subpathStartY = y;
				state.hasCurrentPoint = true;
			}
		}
		final pattern = Canvas.createBitmapPattern(context, buffer[index], state.canvasTextureResolvers, state.allowSmoothing);
		if (pattern == null) return;
		final matrix:Matrix = buffer[index + 1];
		final origin:Array<Float> = Std.isOfType(buffer[index + 2], Array) ? buffer[index + 2] : null;
		if (matrix != null || origin != null)
		{
			pattern.setTransform(cast {
				a: matrix?.a ?? 1, b: matrix?.b ?? 0, c: matrix?.c ?? 0, d: matrix?.d ?? 1,
				e: (matrix?.tx ?? 0) + (origin == null ? 0 : origin[0]), f: (matrix?.ty ?? 0) + (origin == null ? 0 : origin[1])
			});
		}
		state.strokeStyle = pattern;
		state.hasStroke = true;
	}

	private static function drawTriangles(context:CanvasRenderingContext2D, state:CanvasShapeDrawState, buffer:Array<Dynamic>, index:Int):Void
	{
		if (state.hasPendingPath && (state.hasFill || state.hasStroke)) state.flush();
		if (!state.hasFill) return;
		final uvt:Array<Float> = buffer[index + 2];
		final bitmap = state.bitmapSrc;
		if (uvt != null && bitmap == null) return;
		final argumentCount:Int = buffer[index - 1];
		final bounded = argumentCount >= 6;
		final width:Float = bounded ? buffer[index + 4] : state.bitmapW;
		final height:Float = bounded ? buffer[index + 5] : state.bitmapH;
		final surface = bounded && width > 0 && height > 0 ? Canvas.acquireCanvasSurface(state.canvasTextureResolvers.canvasHost, width, height) : null;
		if (bounded && surface == null) return;
		try
		{
			final image = surface == null ? bitmap : Surface.getSurfaceHandle(surface);
			if (surface != null && bitmap != null)
			{
				final pattern = argumentCount == 7 ? surface.context.createPattern(bitmap, buffer[index + 6] ? "repeat" : "no-repeat") : state.fillStyle;
				if (pattern != null)
				{
					surface.context.fillStyle = pattern;
					surface.context.fillRect(0, 0, width, height);
				}
			}
			context.fillStyle = state.fillStyle;
			final vertices:Array<Float> = buffer[index];
			final indices:Array<Float> = buffer[index + 1];
			final culling:String = buffer[index + 3];
			final vertexCount = Std.int(vertices.length / 2);
			final triangleCount = Std.int((indices == null ? vertexCount : indices.length) / 3);
			function valid(vertex:Float):Bool return vertex >= 0 && vertex < vertexCount && vertex == Math.floor(vertex);
			for (triangle in 0...triangleCount)
			{
				final start = triangle * 3;
				final a = indices == null ? start : indices[start];
				final b = indices == null ? start + 1 : indices[start + 1];
				final c = indices == null ? start + 2 : indices[start + 2];
				if (!valid(a) || !valid(b) || !valid(c)) continue;
				drawTriangle(context, state, vertices, Std.int(2 * a), Std.int(2 * b), Std.int(2 * c), culling, uvt, image, width, height);
			}
		}
		catch (error:Dynamic)
		{
			if (surface != null) Canvas.destroyCanvasSurfaceOwned(surface);
			throw error;
		}
		if (surface != null) Canvas.destroyCanvasSurfaceOwned(surface);
	}

	private static function drawTriangle(context:CanvasRenderingContext2D, state:CanvasShapeDrawState, vertices:Array<Float>, a:Int, b:Int, c:Int,
			culling:String, uvt:Array<Float>, image:Dynamic, width:Float, height:Float):Void
	{
		final dx1 = vertices[b] - vertices[a];
		final dx2 = vertices[c] - vertices[a];
		final dy1 = vertices[b + 1] - vertices[a + 1];
		final dy2 = vertices[c + 1] - vertices[a + 1];
		final area = dx1 * dy2 - dy1 * dx2;
		if (!Math.isFinite(area) || area == 0 || (culling == "positive" && area > 0) || (culling == "negative" && area < 0)) return;
		final path = new Path2D();
		path.moveTo(vertices[a], vertices[a + 1]);
		path.lineTo(vertices[b], vertices[b + 1]);
		path.lineTo(vertices[c], vertices[c + 1]);
		path.closePath();
		if (uvt == null)
		{
			final matrix = state.fillMatrix;
			final inverse = state.fillMatrixInverse;
			if (matrix == null || inverse == null) context.fill(path);
			else
			{
				final texturePath = new Path2D();
				texturePath.addPath(path, cast {a: inverse.a, b: inverse.b, c: inverse.c, d: inverse.d, e: inverse.tx, f: inverse.ty});
				context.save();
				context.transform(matrix.a, matrix.b, matrix.c, matrix.d, matrix.tx, matrix.ty);
				context.fill(texturePath);
				context.restore();
			}
			return;
		}
		final stride = uvt.length == vertices.length ? 2 : 3;
		final i = Std.int(a / 2) * stride;
		final j = Std.int(b / 2) * stride;
		final k = Std.int(c / 2) * stride;
		final u = uvt[i] * width;
		final v = uvt[i + 1] * height;
		final du1 = uvt[j] * width - u;
		final du2 = uvt[k] * width - u;
		final dv1 = uvt[j + 1] * height - v;
		final dv2 = uvt[k + 1] * height - v;
		final determinant = du1 * dv2 - du2 * dv1;
		if (!Math.isFinite(determinant) || determinant == 0) return;
		final m11 = (dx1 * dv2 - dx2 * dv1) / determinant;
		final m12 = (dy1 * dv2 - dy2 * dv1) / determinant;
		final m21 = (dx2 * du1 - dx1 * du2) / determinant;
		final m22 = (dy2 * du1 - dy1 * du2) / determinant;
		context.save();
		context.clip(path);
		context.transform(m11, m12, m21, m22, vertices[a] - m11 * u - m21 * v, vertices[a + 1] - m12 * u - m22 * v);
		if (image != null) context.drawImage(image, 0, 0, width, height);
		context.restore();
	}

	private static function drawGradient(command:CanvasShapeCommand<String>, context:CanvasRenderingContext2D, state:CanvasShapeDrawState,
			buffer:Array<Dynamic>, index:Int):Void
	{
		// A gradient is type, packed colors, ratios, matrix, spread, interpolation and focal point; a stroke leads
		// with its thickness.
		final at = command.key == "lineGradientStyle" ? index + 1 : index;
		final matrix:Matrix = buffer[at + 3];
		final paint:String = matrix == null ? null : Reflect.field(matrix, "openflScale9Spread");
		if (paint == null)
		{
			command.draw(context, state, buffer, index);
			return;
		}
		final stroke = paint == "stroke";
		if (!stroke && state.hasPendingPath && (state.hasFill || state.hasStroke)) state.flush();
		final pattern = mappedLinearPattern(context, state, matrix, buffer[at + 1], buffer[at + 2], buffer[at + 4] == "reflect", stroke);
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
			colors:Array<Float>, ratios:Array<Float>, reflect:Bool, stroke:Bool):CanvasPattern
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
		// The bands run along the paint's y axis (Flight places a skewed linear gradient's end point on that axis's
		// normal), so the tile keeps the paint's y axis and runs its x axis along that normal.
		var paintMatrix = Geometry.createMatrix(matrix.d * extent, -matrix.c * extent, matrix.c, matrix.d, matrix.tx, matrix.ty);
		// A stroke paints in laid-out device pixels, as OpenFL's canvas renderer does: the tile is drawn through
		// the context transform and the pattern undoes it, so the tile's hard repeat seams are sampled 1:1
		// instead of magnified and filtered differently by Chromium's software and GPU rasterizers.
		final device:js.html.DOMMatrix = stroke ? (cast context : Dynamic).getTransform() : null;
		if (device != null)
		{
			final p = paintMatrix;
			paintMatrix = Geometry.createMatrix(device.a * p.a + device.c * p.b, device.b * p.a + device.d * p.b, device.a * p.c + device.c * p.d,
				device.b * p.c + device.d * p.d, device.a * p.tx + device.c * p.ty + device.e, device.b * p.tx + device.d * p.ty + device.f);
		}
		if (device == null)
		{
			// A fill: one gradient holding every period's stops, whose seams are hard, as Flash's are. (The
			// per-period clips below antialias each seam, which mixes a seam pixel with the period before it.)
			final tiledColors:Array<Float> = [];
			final tiledRatios:Array<Float> = [];
			function addStop(index:Int, ratio:Float):Void
			{
				tiledColors.push(colors[index]);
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
			tileContext.fillStyle = Canvas.createGradientPattern(tileContext, state.canvasTextureResolvers, "linear", tiledColors, tiledRatios,
				paintMatrix, "pad", "rgb", 0);
			tileContext.fillRect(0, 0, tile.width, tile.height);
		}
		// A stroke: each period is its own few-stop gradient, drawn over the periods before it from the point where
		// it starts. One gradient holding every period's stops is rasterized from a lookup table on Chromium's GPU
		// path, which moves the hard seams between periods across a stroke's thin device-pixel tile; a gradient per
		// period stays exact on both rasterizers, and each seam becomes the antialiased edge of that period's clip.
		else
		{
			final paintDeterminant = paintMatrix.a * paintMatrix.d - paintMatrix.b * paintMatrix.c;
			if (paintDeterminant == 0) return null;
			final inverseB = -paintMatrix.b / paintDeterminant;
			final inverseD = paintMatrix.a / paintDeterminant;
			final inverseTy = (paintMatrix.b * paintMatrix.tx - paintMatrix.a * paintMatrix.ty) / paintDeterminant;
			var top = Math.POSITIVE_INFINITY;
			var bottom = Math.NEGATIVE_INFINITY;
			for (corner in [[0.0, 0.0], [tile.width * 1.0, 0.0], [0.0, tile.height * 1.0], [tile.width * 1.0, tile.height * 1.0]])
			{
				final y = inverseB * corner[0] + inverseD * corner[1] + inverseTy;
				top = Math.min(top, y);
				bottom = Math.max(bottom, y);
			}
			top -= 1;
			bottom += 1;
			for (period in 0...steps)
			{
				final from = period * step;
				final forward = !reflect || period % 2 == 0;
				final periodColors:Array<Float> = [];
				final periodRatios:Array<Float> = [];
				for (offset in 0...colors.length)
				{
					final index = forward ? offset : colors.length - 1 - offset;
					final within = ratios[index] / 255;
					final ratio = from + (forward ? within : 1 - within) * step;
					periodColors.push(colors[index]);
					periodRatios.push(Math.max(0, Math.min(1, reflect ? ratio : Math.min(0.999, ratio))) * 255);
				}
				if (!reflect)
				{
					// A repeat seam blends from the last color into the first over a thousandth of the axis.
					periodColors.push(colors[colors.length - 1]);
					periodRatios.push(from * 255);
					periodColors.push(colors[0]);
					periodRatios.push(Math.min(1, from + 0.001) * 255);
				}
				tileContext.save();
				if (period > 0)
				{
					tileContext.transform(paintMatrix.a, paintMatrix.b, paintMatrix.c, paintMatrix.d, paintMatrix.tx, paintMatrix.ty);
					final x = -half + from * 2 * half;
					tileContext.beginPath();
					tileContext.rect(x, top, 4 * half, bottom - top);
					tileContext.clip();
					tileContext.setTransform(1, 0, 0, 1, 0, 0);
				}
				tileContext.fillStyle = Canvas.createGradientPattern(tileContext, state.canvasTextureResolvers, "linear", periodColors, periodRatios,
					paintMatrix, "pad", "rgb", 0);
				tileContext.fillRect(0, 0, tile.width, tile.height);
				tileContext.restore();
			}
		}
		final pattern = context.createPattern(tile, "no-repeat");
		context.imageSmoothingEnabled = true;
		if (pattern != null && device != null)
		{
			pattern.setTransform(cast device.inverse());
		}
		else if (pattern != null)
		{
			final cosine = Math.cos(Math.atan2(matrix.c, matrix.a));
			pattern.setTransform(cast {e: matrix.tx - matrix.a / cosine * half, f: matrix.ty - matrix.d / cosine * half});
		}
		return pattern;
	}
}
#end
