package openfl.display._internal;

#if openfl_flight_web
import flight.esm.Geometry;
import flight.esm.Path;
import flight.esm.shape.Contract as ShapeCommands;
import flight.esm.types.geometry.Types.Matrix;
import flight.esm.types.shape.Types.Scale9Mapper;
import flight.esm.types.shape.Types.ShapeCommandToken;
import js.Syntax;

/** Keeps OpenFL paint in the same coordinate spaces as its nine-sliced paths. **/
@:noCompletion
class FlightWebScale9Paint
{
	private static inline var GRADIENT_HALF = 819.2;

	public static function register():Void
	{
		ShapeCommands.registerScale9ShapeCommand("beginGradientFill", (out, index, mapper) -> remapGradient(out, Std.int(index), mapper, false));
		ShapeCommands.registerScale9ShapeCommand("lineGradientStyle", (out, index, mapper) -> remapGradient(out, Std.int(index), mapper, true));
		ShapeCommands.registerScale9ShapeCommand("lineTextureStyle", remapBitmapStroke);
	}

	private static function remapGradient(out:Array<ShapeCommandToken>, argumentIndex:Int, mapper:Scale9Mapper, stroke:Bool):Void
	{
		// A gradient is type, packed colors, ratios, matrix, spread, interpolation and focal point; a stroke leads
		// with its thickness.
		final index = stroke ? argumentIndex + 1 : argumentIndex;
		final matrix:Matrix = out[index + 3] ?? Geometry.createMatrix();
		switch (out[index])
		{
			case "linear":
				if (out[index + 4] == "pad") out[index + 3] = remapLinear(matrix, mapper);
				else
				{
					// Keep the phase of repeated paints in the original coordinate system.
					final original = Geometry.cloneMatrix(matrix);
					Reflect.setField(original, "openflScale9Spread", stroke ? "stroke" : "fill");
					out[index + 3] = original;
				}
			case "radial":
				remapRadial(out, index, matrix, mapper);
		}
	}

	private static function remapLinear(matrix:Matrix, mapper:Scale9Mapper):Matrix
	{
		final x = matrix.a * GRADIENT_HALF;
		final y = matrix.b * GRADIENT_HALF;
		final startX = mapper.mapX(matrix.tx - x);
		final startY = mapper.mapY(matrix.ty - y);
		final endX = mapper.mapX(matrix.tx + x);
		final endY = mapper.mapY(matrix.ty + y);
		final a = (endX - startX) / (2 * GRADIENT_HALF);
		final b = (endY - startY) / (2 * GRADIENT_HALF);
		return Geometry.createMatrix(a, b, -b, a, (startX + endX) / 2, (startY + endY) / 2);
	}

	private static function remapRadial(out:Array<ShapeCommandToken>, index:Int, matrix:Matrix, mapper:Scale9Mapper):Void
	{
		final dx = matrix.a * GRADIENT_HALF;
		final dy = matrix.b * GRADIENT_HALF;
		final x = mapper.mapX(matrix.tx);
		final y = mapper.mapY(matrix.ty);
		final radius:Float = Syntax.code("Math.hypot({0}, {1})", mapper.mapX(matrix.tx + dx) - x, mapper.mapY(matrix.ty + dy) - y);
		final focal = Math.max(-1, Math.min(1, out[index + 6]));
		final focusX = mapper.mapX(matrix.tx + dx * focal) - x;
		final focusY = mapper.mapY(matrix.ty + dy * focal) - y;
		final distance:Float = Syntax.code("Math.hypot({0}, {1})", focusX, focusY);
		// The mapped focus may cross into a different grid band from the center.
		final scale = radius / GRADIENT_HALF;
		final a = distance > 0 ? focusX / distance * scale : scale;
		final b = distance > 0 ? focusY / distance * scale : 0;
		out[index + 3] = Geometry.createMatrix(a, b, -b, a, x, y);
		out[index + 6] = radius > 0 ? distance / radius : 0;
	}

	private static function remapBitmapStroke(out:Array<ShapeCommandToken>, argumentIndex:Float, mapper:Scale9Mapper):Void
	{
		final index = Std.int(argumentIndex);
		final path = Path.createPath();
		var next = index + (out[index - 1] : Int);
		while (next < out.length)
		{
			final name:String = out[next];
			if (name == "lineStyle" || name == "endStroke" || name == "lineTextureStyle" || name == "lineGradientStyle") break;
			ShapeCommands.appendShapeGeometryCommand(path, name, out, next + 2);
			next += 2 + (out[next + 1] : Int);
		}
		var left = Math.POSITIVE_INFINITY;
		var top = Math.POSITIVE_INFINITY;
		var right = Math.NEGATIVE_INFINITY;
		var bottom = Math.NEGATIVE_INFINITY;
		var offset = 0;
		for (verb in path.commands)
		{
			final count = Std.int(ShapeCommands.getPathCommandOperandCount(verb));
			offset += count;
			if (count == 0) continue;
			final x = path.data[offset - 2];
			final y = path.data[offset - 1];
			left = Math.min(left, x);
			top = Math.min(top, y);
			right = Math.max(right, x);
			bottom = Math.max(bottom, y);
		}
		final sx = left < right ? (mapper.mapX(right) - mapper.mapX(left)) / (right - left) : 1;
		final sy = top < bottom ? (mapper.mapY(bottom) - mapper.mapY(top)) / (bottom - top) : 1;
		if (sx > 0 && sy > 0)
		{
			final matrix:Matrix = out[index + 1] ?? Geometry.createMatrix();
			out[index + 1] = Geometry.createMatrix(matrix.a * sx, matrix.b * sy, matrix.c * sx, matrix.d * sy, matrix.tx * sx, matrix.ty * sy);
		}
	}
}
#end
