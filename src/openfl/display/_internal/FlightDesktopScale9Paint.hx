package openfl.display._internal;

#if (openfl_flight_native_host && (hl || cpp) && openfl_flight_desktop_scale9_geometry)
import openfl.display._internal.FlightRaw;
import openfl.display._internal.FlightRaw.Ptr;
import openfl.display._internal.FlightRaw.FlightScratch;
import haxe.io.Bytes;

/**
	Remaps OpenFL paint on a nine-sliced desktop render copy, after Flight's mapper has mapped its
	geometry. Gradients follow the mapped grid and pad, bitmap fills and strokes keep their texture
	phase and scale, and shader fills draw their captured bitmap input. This is the same rule the
	browser applies through `FlightWebScale9Paint`, here over Flight's C shape command tokens.
**/
@:noCompletion
#if cpp @:cppInclude("flight_ffi.h") #end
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
		final gridX = grid.x, gridWidth = grid.width;
		final gridY = grid.y, gridHeight = grid.height;
		final width = bounds.width, height = bounds.height;
		final remap = new FlightDesktopScale9Paint(FlightRaw.getShapeCommands(cast source), FlightRaw.getShapeCommands(cast target),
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

	private final source:Ptr;
	private final mapped:Ptr;
	private final mapX:Float->Float;
	private final mapY:Float->Float;
	private final width:Float;
	private final height:Float;
	private final strokeX:Float;
	private final strokeY:Float;
	private final out:Array<Ptr> = [];
	private final created:Array<Ptr> = [];
	// Small out-parameters, and arrays: Flight needs both 8-byte aligned.
	private static final scratch = new FlightScratch();
	private static final arrays = new FlightScratch();
	private var changed = false;
	// Each token is read from Flight once: variants, names and numbers per list, by index.
	private final sourceVariants:Array<Int> = [];
	private final mappedVariants:Array<Int> = [];
	private final sourceStrings:Array<String> = [];
	private final mappedStrings:Array<String> = [];
	private final sourceValues:Array<Float> = [];
	private final mappedValues:Array<Float> = [];

	private function new(source:Ptr, mapped:Ptr, mapX:Float->Float, mapY:Float->Float, width:Float, height:Float, strokeX:Float,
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
		if (mapped != null) for (index in 0...FlightRaw.vecShapeCommandTokenLen(mapped)) out.push(FlightRaw.vecShapeCommandTokenGet(mapped, index));
	}

	private function run():Bool
	{
		if (source == null || mapped == null) return false;
		final length = FlightRaw.vecShapeCommandTokenLen(source);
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
					replace(index, FlightRaw.createShapeCommandTokenFromString("beginTextureFill"));
					out[index + 2] = FlightRaw.vecShapeCommandTokenGet(source, index + 4);
					changed = true;
					replace(index + 3, FlightRaw.createShapeCommandTokenFromNull());
					replace(index + 4, FlightRaw.createShapeCommandTokenFromBoolean(true));
					start = index;
					shaderFill = true;
				}
				else
				{
					replace(index + 2, FlightRaw.createShapeCommandTokenFromNumber(255));
					final opaque = variant(source, index + 4) == BOOLEAN && boolean(source, index + 4);
					replace(index + 3, FlightRaw.createShapeCommandTokenFromNumber(opaque ? 1 : 0));
				}
			}
			if (name == "lineTextureStyle" && (count == 2 || count == 3))
			{
				var paint = bitmapStroke(index + 3, end);
				if (paint == null) paint = variant(source, index + 3) == MATRIX ? matrix(source, index + 3) : [1, 0, 0, 1, 0, 0];
				paint[4] += strokeX;
				paint[5] += strokeY;
				replace(index + 3, matrixToken(paint));
				if (count == 3) replace(index + 4, FlightRaw.createShapeCommandTokenFromNull());
			}
			if (name == "drawPath" && count == 4 && start >= 0 && shaderFill) shaderQuad(index);
			if ((name == "beginGradientFill" || name == "lineGradientStyle") && count == 8)
			{
				// OpenFL's Cairo shape renderer pads linear and radial gradients for scale9 fills and strokes.
				replace(index + 7, FlightRaw.createShapeCommandTokenFromString("pad"));
				final kind = variant(source, index + 2) == STRING ? string(source, index + 2) : null;
				final gradient = variant(source, index + 6) == MATRIX ? matrix(source, index + 6) : [1.0, 0, 0, 1, 0, 0];
				if (kind == "radial")
				{
					final focal = variant(source, index + 9) == NUMBER ? number(source, index + 9) : 0.0;
					final radial = mapRadial(gradient, focal);
					replace(index + 6, matrixToken(radial.matrix));
					replace(index + 9, FlightRaw.createShapeCommandTokenFromNumber(radial.focal));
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
				replace(fill.begin + 1, FlightRaw.createShapeCommandTokenFromNumber(3));
				replace(fill.begin + 3, matrixToken(paint));
				// The native reference extends a nonrepeating scale9 paint at the edge.
				final extend = FlightRaw.createShapeCommandTokenFromBoolean(true);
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
		final length = FlightRaw.vecShapeCommandTokenLen(source);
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
					replace(index + 4, numbersToken(FlightRaw.vecShapeCommandTokenGet(mapped, index + 4), uvt));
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
		replace(index + 3, numbersToken(FlightRaw.vecShapeCommandTokenGet(mapped, index + 3),
			[tx, ty, tx + dx, ty + dy, tx + dx + ex, ty + dy + ey, tx + ex, ty + ey, tx, ty]));
		if (variant(mapped, index + 5) == NUMBERS)
		{
			final values = numbers(mapped, index + 5);
			values[8] = tx;
			values[9] = ty;
			replace(index + 5, numbersToken(FlightRaw.vecShapeCommandTokenGet(mapped, index + 5), values.slice(0, 10)));
		}
	}

	/** Bounds `[x, y, width, height]` of the geometry commands in `[from, to)`, through Flight's path bounds; null when empty. **/
	private function fillBounds(list:Ptr, from:Int, to:Int):Array<Float>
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
		final bounds = [rectangle.x, rectangle.y, rectangle.width,
			rectangle.height];
		flight.Geometry.freeRectangle(rectangle);
		flight.Path.freePathRef(path);
		return found && bounds[2] > 0 && bounds[3] > 0 ? bounds : null;
	}

	private function appendGeometry(path:flight.Path, list:Ptr, name:String, index:Int):Void
	{
		if (name != "drawTriangles")
		{
			FlightRaw.appendShapeGeometryCommand(FlightRaw.fromNative(path), name, list, index + 2);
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
		final polygon = arrays.reserve(48);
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
				arrays.setDouble(corner * 16, vertices[at]);
				arrays.setDouble(corner * 16 + 8, vertices[at + 1]);
			}
			flight.Path.appendPathPolygon(path, FlightRaw.toNative(polygon), 6);
		}
	}

	private static function pathEndpoints(path:flight.Path):Array<Float>
	{
		final length = scratch.reserve(16);
		FlightRaw.getPathCommands(FlightRaw.fromNative(path), null, 0, length);
		final verbs = Bytes.alloc(Std.int(Math.max(1, scratch.getInt32(0))));
		FlightRaw.getPathCommands(FlightRaw.fromNative(path), FlightRaw.bytes(verbs), verbs.length, length);
		FlightRaw.getPathData(FlightRaw.fromNative(path), null, 0, length);
		final dataLength = scratch.getInt32(0);
		final data = arrays.reserve(dataLength * 8);
		FlightRaw.getPathData(FlightRaw.fromNative(path), data, dataLength, length);
		final points = [];
		var offset = 0;
		for (verb in 0...verbs.length)
		{
			final count = FlightRaw.getPathCommandOperandCount(verbs.get(verb));
			offset += count;
			if (count == 0 || offset > dataLength) continue;
			points.push(arrays.getDouble((offset - 2) * 8));
			points.push(arrays.getDouble((offset - 1) * 8));
		}
		return points;
	}

	private function replace(index:Int, token:Ptr):Void
	{
		if (token == null || index >= out.length) return;
		created.push(token);
		out[index] = token;
		changed = true;
	}

	private function matrixToken(values:Array<Float>):Ptr
	{
		final matrix = flight.Geometry.createMatrix(values[0], values[1], values[2], values[3], values[4], values[5]);
		final token = FlightRaw.createShapeCommandTokenFromMatrix(FlightRaw.fromNative(matrix));
		flight.Geometry.freeMatrix(matrix);
		return token;
	}

	private static function numbersToken(like:Ptr, values:Array<Float>):Ptr
	{
		final copy = FlightRaw.getShapeCommandTokenNumbers(like);
		if (copy == null) return null;
		final data = arrays.reserve(values.length * 8);
		for (index in 0...values.length) arrays.setDouble(index * 8, values[index]);
		FlightRaw.setShapeCommandNumbersValues(copy, data, values.length);
		final token = FlightRaw.createShapeCommandTokenFromNumbers(copy);
		FlightRaw.freeShapeCommandNumbers(copy);
		return token;
	}

	private function store(target:DisplayNode):Void
	{
		final list = FlightRaw.vecShapeCommandTokenCreate();
		for (token in out) FlightRaw.vecShapeCommandTokenPush(list, token);
		FlightRaw.setShapeCommands(cast target, list);
		FlightRaw.vecShapeCommandTokenFree(list);
	}

	private function close():Void
	{
		for (token in created) FlightRaw.freeShapeCommandToken(token);
		if (source != null) FlightRaw.vecShapeCommandTokenFree(source);
		if (mapped != null) FlightRaw.vecShapeCommandTokenFree(mapped);
	}

	private function variant(list:Ptr, index:Int):Int
	{
		final cache = list == source ? sourceVariants : mappedVariants;
		while (cache.length <= index) cache.push(-2);
		var value = cache[index];
		if (value == -2)
		{
			value = FlightRaw.getShapeCommandTokenVariant(FlightRaw.vecShapeCommandTokenGet(list, index));
			cache[index] = value;
		}
		return value;
	}

	private function number(list:Ptr, index:Int):Float
	{
		final cache = list == source ? sourceValues : mappedValues;
		while (cache.length <= index) cache.push(Math.NaN);
		var value = cache[index];
		if (Math.isNaN(value))
		{
			FlightRaw.getShapeCommandTokenNumber(FlightRaw.vecShapeCommandTokenGet(list, index), scratch.reserve(16));
			value = scratch.getDouble(0);
			cache[index] = value;
		}
		return value;
	}

	private function boolean(list:Ptr, index:Int):Bool
	{
		final out = scratch.reserve(16);
		scratch.setDouble(0, 0);
		FlightRaw.getShapeCommandTokenBoolean(FlightRaw.vecShapeCommandTokenGet(list, index), out);
		return scratch.getInt32(0) & 0xFF != 0;
	}

	private function string(list:Ptr, index:Int):String
	{
		final cache = list == source ? sourceStrings : mappedStrings;
		while (cache.length <= index) cache.push(null);
		if (cache[index] != null) return cache[index];
		final value = FlightRaw.getShapeCommandTokenString(FlightRaw.vecShapeCommandTokenGet(list, index));
		cache[index] = value ?? "";
		return value;
	}

	private function numbers(list:Ptr, index:Int):Array<Float>
	{
		final copy = FlightRaw.getShapeCommandTokenNumbers(FlightRaw.vecShapeCommandTokenGet(list, index));
		if (copy == null) return [];
		FlightRaw.getShapeCommandNumbersValues(copy, null, 0, scratch.reserve(16));
		final length = scratch.getInt32(0);
		final data = arrays.reserve(length * 8);
		FlightRaw.getShapeCommandNumbersValues(copy, data, length, scratch.reserve(16));
		FlightRaw.freeShapeCommandNumbers(copy);
		return [for (at in 0...length) arrays.getDouble(at * 8)];
	}

	private static function matrix(list:Ptr, index:Int):Array<Float>
	{
		final value = FlightRaw.getShapeCommandTokenMatrix(FlightRaw.vecShapeCommandTokenGet(list, index));
		if (value == null) return [1, 0, 0, 1, 0, 0];
		final matrix:flight.Matrix = FlightRaw.toNative(value);
		final values = [matrix.a, matrix.b, matrix.c, matrix.d, matrix.tx, matrix.ty];
		flight.Geometry.freeMatrix(matrix);
		return values;
	}

	private function textureSize(list:Ptr, index:Int):Array<Float>
	{
		final size = scratch.reserve(16);
		#if cpp final base = FlightRaw.star(size); #end
		final out = #if hl size #else untyped __cpp__("(double *)({0})", base) #end;
		if (!Scale9GeometryAbi.textureSize(#if hl FlightRaw.vecShapeCommandTokenGet(list, index) #else FlightRaw.star(FlightRaw.vecShapeCommandTokenGet(list, index)) #end, out)) return null;
		return [scratch.getDouble(0), scratch.getDouble(8)];
	}

	private static inline function hypot(x:Float, y:Float):Float return Math.sqrt(x * x + y * y);
}

#if cpp
@:include("openfl_desktop_graphics.h")
#end
private extern class Scale9GeometryAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_graphics_map_scale9_geometry") #else @:native("openfl_desktop_graphics_map_scale9_geometry") #end
	static function map(target:DisplayNode, source:DisplayNode, grid:flight.Rectangle, bounds:flight.Rectangle, scaleX:Float, scaleY:Float):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_graphics_texture_token_size") #else @:native("openfl_desktop_graphics_texture_token_size") #end
	static function textureSize(token:#if hl hl.Bytes #else cpp.Star<cpp.Void> #end, out:#if hl hl.Bytes #else cpp.RawPointer<cpp.Float64> #end):Bool;
}
#end
