package openfl.display._internal;

#if (openfl_flight_native_host && hl && openfl_flight_desktop_scale9_geometry)
import flight._hl.NativeStringFfi;
import flight._hl.raw.RawA;
import flight._hl.raw.RawC1;
import flight._hl.raw.RawF;
import flight._hl.raw.RawG1;
import flight._hl.raw.RawG2;
import flight._hl.raw.RawS1;
import flight._hl.raw.RawV;
import haxe.io.Bytes;

/**
	Remaps OpenFL paint on a nine-sliced desktop render copy, after Flight's mapper has mapped its
	geometry. Gradients follow the mapped grid and pad, bitmap fills and strokes keep their texture
	phase and scale, and shader fills draw their captured bitmap input. This is the same rule the
	browser applies through `FlightWebScale9Paint`, here over Flight's C shape command tokens.
**/
@:noCompletion
class FlightDesktopScale9Paint
{
	private static inline var GRADIENT_HALF = 819.2;
	private static inline var BOOLEAN = 0;
	private static inline var MATRIX = 1;
	private static inline var NUMBER = 3;
	private static inline var NUMBERS = 4;
	private static inline var STRING = 5;
	private static inline var TEXTURE = 6;

	/** Maps `source` into `target` (geometry through Flight, then paint) and returns false when Flight refuses. **/
	public static function map(target:DisplayNode, source:DisplayNode, grid:flight.Rectangle, bounds:flight.Rectangle, scaleX:Float, scaleY:Float,
			strokeX:Float, strokeY:Float):Bool
	{
		if (!Scale9GeometryAbi.map(target, source, grid, bounds, scaleX, scaleY)) return false;
		final gridX = RawG2.getRectangleX(cast grid), gridWidth = RawG2.getRectangleWidth(cast grid);
		final gridY = RawG2.getRectangleY(cast grid), gridHeight = RawG2.getRectangleHeight(cast grid);
		final width = RawG2.getRectangleWidth(cast bounds), height = RawG2.getRectangleHeight(cast bounds);
		final remap = new FlightDesktopScale9Paint(RawG2.getShapeCommands(cast source), RawG2.getShapeCommands(cast target),
			axis(gridX, gridWidth, width, scaleX), axis(gridY, gridHeight, height, scaleY), width, height, strokeX, strokeY);
		final changed = remap.run();
		if (changed) remap.store(target);
		remap.close();
		return true;
	}

	/** OpenFL's scale9 axis: borders keep their size and the center absorbs the rest, or everything shrinks when the borders overflow. **/
	public static function axis(start:Float, center:Float, size:Float, scale:Float):Float->Float
	{
		final border = size - center;
		final room = size * scale - border;
		return position -> if (position <= start) room < 0 ? position * size * scale / border : position;
			else if (position >= start + center) { final edge = position - center; room < 0 ? edge * size * scale / border : edge + room; }
			else if (room < 0) start * size * scale / border;
			else start + room * (position - start) / center;
	}

	private final source:hl.Bytes;
	private final mapped:hl.Bytes;
	private final mapX:Float->Float;
	private final mapY:Float->Float;
	private final width:Float;
	private final height:Float;
	private final strokeX:Float;
	private final strokeY:Float;
	private final out:Array<hl.Bytes> = [];
	private final created:Array<hl.Bytes> = [];
	private final scratch = Bytes.alloc(16);
	private var changed = false;
	// Each token is read from Flight once: variants, names and numbers per list, by index.
	private final sourceVariants:Array<Int> = [];
	private final mappedVariants:Array<Int> = [];
	private final sourceStrings:Array<String> = [];
	private final mappedStrings:Array<String> = [];
	private final sourceValues:Array<Float> = [];
	private final mappedValues:Array<Float> = [];

	private function new(source:hl.Bytes, mapped:hl.Bytes, mapX:Float->Float, mapY:Float->Float, width:Float, height:Float, strokeX:Float,
			strokeY:Float)
	{
		this.source = source;
		this.mapped = mapped;
		this.mapX = mapX;
		this.mapY = mapY;
		this.width = width;
		this.height = height;
		this.strokeX = strokeX;
		this.strokeY = strokeY;
		if (mapped != null) for (index in 0...RawV.vecShapeCommandTokenLen(mapped)) out.push(RawV.vecShapeCommandTokenGet(mapped, index));
	}

	private function run():Bool
	{
		if (source == null || mapped == null) return false;
		final length = RawV.vecShapeCommandTokenLen(source);
		var start = -1;
		var shaderFill = false;
		final fills = new Array<{begin:Int, end:Int, shader:Bool}>();
		var index = 0;
		while (index + 1 < length && variant(source, index) == STRING && variant(source, index + 1) == NUMBER)
		{
			final name = string(source, index);
			final count = Std.int(number(source, index + 1));
			final end = index + 2 + count;
			if (end > length) return changed;
			if (name == "beginFill" || name == "beginTextureFill" || name == "beginGradientFill" || name == "endFill")
			{
				if (start >= 0) fills.push({begin: start, end: index, shader: shaderFill});
				start = -1;
				if (name == "beginTextureFill" && count == 2)
				{
					start = index;
					shaderFill = false;
				}
			}
			if (name == "beginFill" && count == 3)
			{
				// Shader fills use their captured first bitmap input on the software path.
				if (variant(source, index + 4) == TEXTURE)
				{
					replace(index, RawC1.createShapeCommandTokenFromString(@:privateAccess "beginTextureFill".toUtf8()));
					out[index + 2] = RawV.vecShapeCommandTokenGet(source, index + 4);
					changed = true;
					replace(index + 3, RawC1.createShapeCommandTokenFromNull());
					replace(index + 4, RawC1.createShapeCommandTokenFromBoolean(true));
					start = index;
					shaderFill = true;
				}
				else
				{
					replace(index + 2, RawC1.createShapeCommandTokenFromNumber(255));
					final opaque = variant(source, index + 4) == BOOLEAN && boolean(source, index + 4);
					replace(index + 3, RawC1.createShapeCommandTokenFromNumber(opaque ? 1 : 0));
				}
			}
			if (name == "lineTextureStyle" && (count == 2 || count == 3))
			{
				var paint = bitmapStroke(index + 3, end);
				if (paint == null) paint = variant(source, index + 3) == MATRIX ? matrix(source, index + 3) : [1, 0, 0, 1, 0, 0];
				paint[4] += strokeX;
				paint[5] += strokeY;
				replace(index + 3, matrixToken(paint));
				if (count == 3) replace(index + 4, RawC1.createShapeCommandTokenFromNull());
			}
			if (name == "drawPath" && count == 4 && start >= 0 && shaderFill) shaderQuad(index);
			if ((name == "beginGradientFill" || name == "lineGradientStyle") && count == 8)
			{
				// OpenFL's Cairo shape renderer pads linear and radial gradients for scale9 fills and strokes.
				replace(index + 7, RawC1.createShapeCommandTokenFromString(@:privateAccess "pad".toUtf8()));
				final kind = variant(source, index + 2) == STRING ? string(source, index + 2) : null;
				final gradient = variant(source, index + 6) == MATRIX ? matrix(source, index + 6) : [1.0, 0, 0, 1, 0, 0];
				if (kind == "radial")
				{
					final focal = variant(source, index + 9) == NUMBER ? number(source, index + 9) : 0.0;
					final radial = mapRadial(gradient, focal);
					replace(index + 6, matrixToken(radial.matrix));
					replace(index + 9, RawC1.createShapeCommandTokenFromNumber(radial.focal));
				}
				else if (kind == "linear") replace(index + 6, matrixToken(mapLinear(gradient)));
			}
			index = end;
		}
		if (start >= 0) fills.push({begin: start, end: index, shader: shaderFill});
		fills.reverse();
		for (fill in fills)
		{
			if (fill.shader)
			{
				final size = textureSize(source, fill.begin + 4);
				if (size != null) triangleUvs(fill.begin + 5, fill.end, Math.ffloor(width) / size[0], Math.ffloor(height) / size[1]);
			}
			else
			{
				final paint = bitmapFill(fill.begin, fill.end);
				if (paint == null) continue;
				replace(fill.begin + 1, RawC1.createShapeCommandTokenFromNumber(3));
				replace(fill.begin + 3, matrixToken(paint));
				// The native reference extends a nonrepeating scale9 paint at the edge.
				final extend = RawC1.createShapeCommandTokenFromBoolean(true);
				created.push(extend);
				out.insert(fill.begin + 4, extend);
				changed = true;
			}
		}
		return changed;
	}

	private function mapLinear(matrix:Array<Float>):Array<Float>
	{
		final a = matrix[0], b = matrix[1], tx = matrix[4], ty = matrix[5];
		final startX = mapX(tx - a * GRADIENT_HALF), startY = mapY(ty - b * GRADIENT_HALF);
		final endX = mapX(tx + a * GRADIENT_HALF), endY = mapY(ty + b * GRADIENT_HALF);
		final na = (endX - startX) / (2 * GRADIENT_HALF);
		final nb = (endY - startY) / (2 * GRADIENT_HALF);
		return [na, nb, -nb, na, (startX + endX) / 2, (startY + endY) / 2];
	}

	private function mapRadial(matrix:Array<Float>, focal:Float):{matrix:Array<Float>, focal:Float}
	{
		final a = matrix[0], b = matrix[1], x = matrix[4], y = matrix[5];
		final centerX = mapX(x), centerY = mapY(y);
		final dx = a * GRADIENT_HALF, dy = b * GRADIENT_HALF;
		final radius = hypot(mapX(x + dx) - centerX, mapY(y + dy) - centerY);
		focal = Math.max(-1, Math.min(1, focal));
		final focusX = mapX(x + dx * focal) - centerX;
		final focusY = mapY(y + dy * focal) - centerY;
		final distance = hypot(focusX, focusY);
		// The reference uses a circle whose axis points toward the remapped focus.
		final scale = radius / GRADIENT_HALF;
		final na = distance > 0 ? focusX / distance * scale : scale;
		final nb = distance > 0 ? focusY / distance * scale : 0;
		return {matrix: [na, nb, -nb, na, centerX, centerY], focal: radius > 0 ? distance / radius : 0};
	}

	private function bitmapStroke(matrixIndex:Int, commandsStart:Int):Array<Float>
	{
		// The reference tracks stroke endpoints when it measures the texture scale.
		final path:flight.Path = flight.Path.createPath(-1);
		final length = RawV.vecShapeCommandTokenLen(source);
		var index = commandsStart;
		while (index + 1 < length && variant(source, index) == STRING && variant(source, index + 1) == NUMBER)
		{
			final name = string(source, index);
			if (name == "lineStyle" || name == "lineTextureStyle" || name == "lineGradientStyle") break;
			final end = index + 2 + Std.int(number(source, index + 1));
			if (end > length)
			{
				flight.Path.freePathRef(path);
				return null;
			}
			appendGeometry(path, source, name, index);
			index = end;
		}
		final points = pathEndpoints(path);
		flight.Path.freePathRef(path);
		var left = Math.POSITIVE_INFINITY, top = Math.POSITIVE_INFINITY, right = Math.NEGATIVE_INFINITY, bottom = Math.NEGATIVE_INFINITY;
		var point = 0;
		while (point + 1 < points.length)
		{
			left = Math.min(left, points[point]);
			right = Math.max(right, points[point]);
			top = Math.min(top, points[point + 1]);
			bottom = Math.max(bottom, points[point + 1]);
			point += 2;
		}
		final sx = left < right ? (mapX(right) - mapX(left)) / (right - left) : 1.0;
		final sy = top < bottom ? (mapY(bottom) - mapY(top)) / (bottom - top) : 1.0;
		if (!(sx > 0 && sy > 0)) return null;
		if (variant(source, matrixIndex) != MATRIX) return [sx, 0, 0, sy, 0, 0];
		final m = matrix(source, matrixIndex);
		return [m[0] * sx, m[1] * sy, m[2] * sx, m[3] * sy, m[4] * sx, m[5] * sy];
	}

	private function bitmapFill(begin:Int, end:Int):Array<Float>
	{
		final size = textureSize(source, begin + 2);
		if (size == null) return null;
		triangleUvs(begin + 4, end, Math.ffloor(width) / size[0], Math.ffloor(height) / size[1]);
		final before = fillBounds(source, begin + 4, end);
		final after = fillBounds(mapped, begin + 4, end);
		if (before == null || after == null) return null;
		final sx = after[2] / before[2];
		final sy = after[3] / before[3];
		// Keep the texture phase at the start of the fill when its extent changes.
		final dx = after[0] % (size[0] * sx) - (before[0] % size[0]) * sx;
		final dy = after[1] % (size[1] * sy) - (before[1] % size[1]) * sy;
		if (variant(source, begin + 3) != MATRIX) return [sx, 0, 0, sy, dx, dy];
		final m = matrix(source, begin + 3);
		return [m[0] * sx, m[1] * sy, m[2] * sx, m[3] * sy, m[4] * sx + dx, m[5] * sy + dy];
	}

	private function triangleUvs(from:Int, to:Int, scaleU:Float, scaleV:Float):Void
	{
		var index = from;
		while (index + 1 < to && variant(mapped, index) == STRING && variant(mapped, index + 1) == NUMBER)
		{
			final end = index + 2 + Std.int(number(mapped, index + 1));
			if (end > to) return;
			if (string(mapped, index) == "drawTriangles" && end - index >= 6 && variant(mapped, index + 2) == NUMBERS && variant(mapped, index + 4) == NUMBERS)
			{
				final vertices = numbers(mapped, index + 2).length;
				final uvt = numbers(mapped, index + 4);
				final stride = vertices == uvt.length ? 2 : 3;
				// Cairo uses the original graphics bounds as the texture coordinate basis when any U or V exceeds one.
				var exceeds = false;
				var at = 0;
				while (at < uvt.length && !exceeds)
				{
					exceeds = uvt[at] > 1 || (at + 1 < uvt.length && uvt[at + 1] > 1);
					at += stride;
				}
				if (exceeds)
				{
					at = 0;
					while (at + 1 < uvt.length)
					{
						uvt[at] *= scaleU;
						uvt[at + 1] *= scaleV;
						at += stride;
					}
					replace(index + 4, numbersToken(RawV.vecShapeCommandTokenGet(mapped, index + 4), uvt));
				}
			}
			index = end;
		}
	}

	private function shaderQuad(index:Int):Void
	{
		if (variant(source, index + 5) != NUMBERS) return;
		final quad = numbers(source, index + 5);
		if (quad.length < 12) return;
		final w = quad[2], h = quad[3], a = quad[4], b = quad[5], c = quad[6], d = quad[7];
		final tx = quad[8] + mapX(quad[10]), ty = quad[9] + mapY(quad[11]);
		final dx = a * w, dy = b * w, ex = c * h, ey = d * h;
		replace(index + 3, numbersToken(RawV.vecShapeCommandTokenGet(mapped, index + 3),
			[tx, ty, tx + dx, ty + dy, tx + dx + ex, ty + dy + ey, tx + ex, ty + ey, tx, ty]));
		if (variant(mapped, index + 5) == NUMBERS)
		{
			final values = numbers(mapped, index + 5);
			values[8] = tx;
			values[9] = ty;
			replace(index + 5, numbersToken(RawV.vecShapeCommandTokenGet(mapped, index + 5), values.slice(0, 10)));
		}
	}

	/** Bounds `[x, y, width, height]` of the geometry commands in `[from, to)`, through Flight's path bounds; null when empty. **/
	private function fillBounds(list:hl.Bytes, from:Int, to:Int):Array<Float>
	{
		final path:flight.Path = flight.Path.createPath(-1);
		var index = from;
		while (index + 1 < to && variant(list, index) == STRING && variant(list, index + 1) == NUMBER)
		{
			final end = index + 2 + Std.int(number(list, index + 1));
			if (end > to)
			{
				flight.Path.freePathRef(path);
				return null;
			}
			appendGeometry(path, list, string(list, index), index);
			index = end;
		}
		final rectangle = flight.Geometry.createRectangle(0, 0, 0, 0);
		final found = flight.Path.getPathBounds(path, rectangle);
		final bounds = [RawG2.getRectangleX(cast rectangle), RawG2.getRectangleY(cast rectangle), RawG2.getRectangleWidth(cast rectangle),
			RawG2.getRectangleHeight(cast rectangle)];
		flight.Geometry.freeRectangle(rectangle);
		flight.Path.freePathRef(path);
		return found && bounds[2] > 0 && bounds[3] > 0 ? bounds : null;
	}

	private function appendGeometry(path:flight.Path, list:hl.Bytes, name:String, index:Int):Void
	{
		if (name != "drawTriangles")
		{
			RawA.appendShapeGeometryCommand(cast path, @:privateAccess name.toUtf8(), list, index + 2);
			return;
		}
		if (variant(list, index + 2) != NUMBERS) return;
		final vertices = numbers(list, index + 2);
		final indices = variant(list, index + 3) == NUMBERS ? numbers(list, index + 3) : null;
		final culling = variant(list, index + 5) == STRING ? string(list, index + 5) : null;
		final count = indices == null ? Std.int(vertices.length / 2) : indices.length;
		final vertexCount = Std.int(vertices.length / 2);
		final offset = (slot:Int) -> {
			final vertex = indices == null ? slot : indices[slot];
			vertex >= 0 && vertex == Math.ffloor(vertex) && vertex < vertexCount ? Std.int(vertex) * 2 : -1;
		};
		final polygon = Bytes.alloc(48);
		var first = 0;
		while (first + 2 < count)
		{
			final a = offset(first), b = offset(first + 1), c = offset(first + 2);
			first += 3;
			if (a < 0 || b < 0 || c < 0) continue;
			final area = (vertices[b] - vertices[a]) * (vertices[c + 1] - vertices[a + 1]) - (vertices[b + 1] - vertices[a + 1]) * (vertices[c] - vertices[a]);
			if (!Math.isFinite(area) || area == 0) continue;
			if (culling == "positive" && area > 0 || culling == "negative" && area < 0) continue;
			for (corner in 0...3)
			{
				final at = [a, b, c][corner];
				polygon.setDouble(corner * 16, vertices[at]);
				polygon.setDouble(corner * 16 + 8, vertices[at + 1]);
			}
			flight.Path.appendPathPolygon(path, polygon.getData().bytes, 6);
		}
	}

	private static function pathEndpoints(path:flight.Path):Array<Float>
	{
		final length = Bytes.alloc(8);
		RawG1.getPathCommands(cast path, null, 0, length.getData().bytes);
		final verbs = Bytes.alloc(Std.int(Math.max(1, length.getInt32(0))));
		RawG1.getPathCommands(cast path, verbs.getData().bytes, verbs.length, length.getData().bytes);
		RawG1.getPathData(cast path, null, 0, length.getData().bytes);
		final dataLength = length.getInt32(0);
		final data = Bytes.alloc(Std.int(Math.max(8, dataLength * 8)));
		RawG1.getPathData(cast path, data.getData().bytes, dataLength, length.getData().bytes);
		final points = [];
		var offset = 0;
		for (verb in 0...verbs.length)
		{
			final count = RawG1.getPathCommandOperandCount(verbs.get(verb));
			offset += count;
			if (count == 0 || offset > dataLength) continue;
			points.push(data.getDouble((offset - 2) * 8));
			points.push(data.getDouble((offset - 1) * 8));
		}
		return points;
	}

	private function replace(index:Int, token:hl.Bytes):Void
	{
		if (token == null || index >= out.length) return;
		created.push(token);
		out[index] = token;
		changed = true;
	}

	private function matrixToken(values:Array<Float>):hl.Bytes
	{
		final matrix = flight.Geometry.createMatrix(values[0], values[1], values[2], values[3], values[4], values[5]);
		final token = RawC1.createShapeCommandTokenFromMatrix(cast matrix);
		flight.Geometry.freeMatrix(matrix);
		return token;
	}

	private static function numbersToken(like:hl.Bytes, values:Array<Float>):hl.Bytes
	{
		final copy = RawG2.getShapeCommandTokenNumbers(like);
		if (copy == null) return null;
		final data = Bytes.alloc(Std.int(Math.max(8, values.length * 8)));
		for (index in 0...values.length) data.setDouble(index * 8, values[index]);
		RawS1.setShapeCommandNumbersValues(copy, data.getData().bytes, values.length);
		final token = RawC1.createShapeCommandTokenFromNumbers(copy);
		RawF.freeShapeCommandNumbers(copy);
		return token;
	}

	private function store(target:DisplayNode):Void
	{
		final list = RawV.vecShapeCommandTokenCreate();
		for (token in out) RawV.vecShapeCommandTokenPush(list, token);
		RawS1.setShapeCommands(cast target, list);
		RawV.vecShapeCommandTokenFree(list);
	}

	private function close():Void
	{
		for (token in created) RawF.freeShapeCommandToken(token);
		if (source != null) RawV.vecShapeCommandTokenFree(source);
		if (mapped != null) RawV.vecShapeCommandTokenFree(mapped);
	}

	private function variant(list:hl.Bytes, index:Int):Int
	{
		final cache = list == source ? sourceVariants : mappedVariants;
		while (cache.length <= index) cache.push(-2);
		var value = cache[index];
		if (value == -2)
		{
			value = RawG2.getShapeCommandTokenVariant(RawV.vecShapeCommandTokenGet(list, index));
			cache[index] = value;
		}
		return value;
	}

	private function number(list:hl.Bytes, index:Int):Float
	{
		final cache = list == source ? sourceValues : mappedValues;
		while (cache.length <= index) cache.push(Math.NaN);
		var value = cache[index];
		if (Math.isNaN(value))
		{
			RawG2.getShapeCommandTokenNumber(RawV.vecShapeCommandTokenGet(list, index), scratch.getData().bytes);
			value = scratch.getDouble(0);
			cache[index] = value;
		}
		return value;
	}

	private function boolean(list:hl.Bytes, index:Int):Bool
	{
		scratch.set(0, 0);
		RawG2.getShapeCommandTokenBoolean(RawV.vecShapeCommandTokenGet(list, index), scratch.getData().bytes);
		return scratch.get(0) != 0;
	}

	private function string(list:hl.Bytes, index:Int):String
	{
		final cache = list == source ? sourceStrings : mappedStrings;
		while (cache.length <= index) cache.push(null);
		if (cache[index] != null) return cache[index];
		final value = RawG2.getShapeCommandTokenString(RawV.vecShapeCommandTokenGet(list, index));
		final text = value == null ? "" : @:privateAccess String.fromUTF8(value);
		if (value != null) NativeStringFfi.freeString(value);
		cache[index] = text;
		return value == null ? null : text;
	}

	private function numbers(list:hl.Bytes, index:Int):Array<Float>
	{
		final copy = RawG2.getShapeCommandTokenNumbers(RawV.vecShapeCommandTokenGet(list, index));
		if (copy == null) return [];
		RawG2.getShapeCommandNumbersValues(copy, null, 0, scratch.getData().bytes);
		final length = scratch.getInt32(0);
		final data = Bytes.alloc(Std.int(Math.max(8, length * 8)));
		RawG2.getShapeCommandNumbersValues(copy, data.getData().bytes, length, scratch.getData().bytes);
		RawF.freeShapeCommandNumbers(copy);
		return [for (at in 0...length) data.getDouble(at * 8)];
	}

	private static function matrix(list:hl.Bytes, index:Int):Array<Float>
	{
		final value = RawG2.getShapeCommandTokenMatrix(RawV.vecShapeCommandTokenGet(list, index));
		if (value == null) return [1, 0, 0, 1, 0, 0];
		final m:flight.Matrix = cast value;
		final values = [RawG1.getMatrixA(value), RawG1.getMatrixB(value), RawG1.getMatrixC(value), RawG1.getMatrixD(value), RawG1.getMatrixTx(value),
			RawG1.getMatrixTy(value)];
		flight.Geometry.freeMatrix(m);
		return values;
	}

	private function textureSize(list:hl.Bytes, index:Int):Array<Float>
	{
		final size = Bytes.alloc(16);
		if (!Scale9GeometryAbi.textureSize(RawV.vecShapeCommandTokenGet(list, index), size.getData().bytes)) return null;
		return [size.getDouble(0), size.getDouble(8)];
	}

	private static inline function hypot(x:Float, y:Float):Float return Math.sqrt(x * x + y * y);
}

private extern class Scale9GeometryAbi
{
	@:hlNative("flight", "openfl_desktop_graphics_map_scale9_geometry")
	static function map(target:DisplayNode, source:DisplayNode, grid:flight.Rectangle, bounds:flight.Rectangle, scaleX:Float, scaleY:Float):Bool;

	@:hlNative("flight", "openfl_desktop_graphics_texture_token_size")
	static function textureSize(token:hl.Bytes, out:hl.Bytes):Bool;
}
#end
