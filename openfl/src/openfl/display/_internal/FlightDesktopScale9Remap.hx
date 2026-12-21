package openfl.display._internal;

#if (openfl_flight_native_host && (hl || cpp) && openfl_flight_desktop_scale9_export)
import haxe.io.Bytes;
import openfl.display._internal.FlightRaw;
import openfl.display._internal.FlightRaw.FlightScratch;
import openfl.display._internal.FlightRaw.Ptr;

#if hl
private typedef BufferData = hl.Bytes;
#else
private typedef BufferData = cpp.Star<cpp.UInt8>;
#end

/**
	The Haxe scale9 remap of a desktop render copy, beside the Rust one (`openfl_desktop_graphics_map_scale9`).
	One native call has Flight map the geometry and write the source and mapped commands as Flight flat shape
	command buffers (`write_shape_command_buffer`). The OpenFL paint rules and the registered drawTriangles
	rule then run here over those buffers, and one native call reads the result back
	(`read_shape_command_buffer`). Only bitmap fills and bitmap strokes call Flight's path functions, once per
	geometry command, to measure their extent. The rules are the Rust remap's, step for step.
**/
@:noCompletion
@:unreflective
class FlightDesktopScale9Remap
{
	private static inline var GRADIENT_HALF = 819.2;
	private static inline var NULL = 0;
	private static inline var BOOLEAN = 1;
	private static inline var NUMBER = 2;
	private static inline var STRING = 3;
	private static inline var NUMBERS = 4;
	private static inline var MATRIX = 5;
	private static inline var TEXTURE = 6;

	private static var exported:Bytes;
	private static var output:Bytes;
	private static final arrays = new FlightScratch();
	private static final scratch = new FlightScratch();

	/** Maps `source` into `target`. Returns false when Flight cannot write or read either command list. **/
	public static function map(target:DisplayNode, source:DisplayNode, grid:flight.Rectangle, bounds:flight.Rectangle, scaleX:Float,
			scaleY:Float, strokeX:Float, strokeY:Float):Bool
	{
		if (exported == null) exported = Bytes.alloc(4096);
		var size = Scale9Abi.export(target, source, grid, bounds, scaleX, scaleY, data(exported), exported.length);
		if (size > exported.length)
		{
			exported = Bytes.alloc(size * 2);
			size = Scale9Abi.export(target, source, grid, bounds, scaleX, scaleY, data(exported), exported.length);
		}
		if (size == 0 || size > exported.length) return false;
		targetNode = target;
		sourceNode = source;
		final remap = new FlightDesktopScale9Remap(exported, axis(grid.x, grid.width, bounds.width, scaleX),
			axis(grid.y, grid.height, bounds.height, scaleY), bounds.width, bounds.height, strokeX, strokeY);
		remap.run();
		final length = remap.encode();
		remap.close();
		targetNode = null;
		sourceNode = null;
		return Scale9Abi.importCommands(target, source, data(output), length);
	}

	/** OpenFL's scale9 axis: borders keep their size and the center absorbs the rest, or all of it shrinks when the borders overflow. **/
	public static function axis(start:Float, center:Float, size:Float, scale:Float):Float->Float
	{
		final border = size - center;
		final room = size * scale - border;
		return position -> if (position <= start) room < 0 ? position * size * scale / border : position;
			else if (position >= start + center) { final edge = position - center; room < 0 ? edge * size * scale / border : edge + room; }
			else if (room < 0) start * size * scale / border;
			else start + room * (position - start) / center;
	}

	private static inline function data(bytes:Bytes):BufferData
		return #if hl bytes.getData() #else cpp.Pointer.arrayElem(bytes.getData(), 0).ptr #end;

	private final bytes:Bytes;
	// The nodes of the current map; hxcpp cannot pass native node pointers through a reflective constructor.
	private static var targetNode:DisplayNode;
	private static var sourceNode:DisplayNode;
	private final mapX:Float->Float;
	private final mapY:Float->Float;
	private final width:Float;
	private final height:Float;
	private final strokeX:Float;
	private final strokeY:Float;
	// Source tokens: tag and first payload slot, in `bytes`.
	private final sourceTags:Array<Int> = [];
	private final sourceSlots:Array<Int> = [];
	// Mapped tokens: tag and first payload slot in `bytes`, or a replacement payload.
	private final tags:Array<Int> = [];
	private final slots:Array<Int> = [];
	private final payloads:Array<Array<Float>> = [];
	private final textureSizes:Array<Float> = [];
	private var sourceCommands:Ptr;
	private var targetCommands:Ptr;

	private function new(bytes:Bytes, mapX:Float->Float, mapY:Float->Float, width:Float,
			height:Float, strokeX:Float, strokeY:Float)
	{
		this.bytes = bytes;
		this.mapX = mapX;
		this.mapY = mapY;
		this.width = width;
		this.height = height;
		this.strokeX = strokeX;
		this.strokeY = strokeY;
		final sourceLength = Std.int(bytes.getDouble(0));
		decode(1, sourceTags, sourceSlots);
		final mappedStart = 2 + sourceLength;
		decode(mappedStart, tags, slots);
		for (_ in 0...tags.length) payloads.push(null);
		var at = mappedStart + Std.int(bytes.getDouble((mappedStart - 1) * 8));
		final textures = Std.int(bytes.getDouble(at * 8));
		for (index in 0...textures * 2) textureSizes.push(bytes.getDouble((at + 1 + index) * 8));
	}

	// A flat buffer at `start`: the token count, one tag per token, then the payloads.
	private function decode(start:Int, outTags:Array<Int>, outSlots:Array<Int>):Void
	{
		final count = Std.int(bytes.getDouble(start * 8));
		var slot = start + 1 + count;
		for (index in 0...count)
		{
			final tag = Std.int(bytes.getDouble((start + 1 + index) * 8));
			outTags.push(tag);
			outSlots.push(slot);
			slot += switch (tag)
			{
				case NULL: 0;
				case BOOLEAN | NUMBER | TEXTURE: 1;
				case STRING | NUMBERS: 1 + Std.int(bytes.getDouble(slot * 8));
				case MATRIX: 6;
				default: 0;
			}
		}
	}

	private function run():Void
	{
		mapTriangles();
		paints();
	}

	// The registered drawTriangles rule: Flight's C map call has no bounds state, so its vertices are mapped here.
	private function mapTriangles():Void
	{
		var index = 0;
		while (index + 1 < tags.length && tags[index] == STRING && tags[index + 1] == NUMBER)
		{
			final end = index + 2 + Std.int(mappedNumber(index + 1));
			if (mappedString(index) == "drawTriangles" && index + 2 < tags.length && tags[index + 2] == NUMBERS)
			{
				final vertices = mappedNumbers(index + 2);
				var at = 0;
				while (at + 1 < vertices.length)
				{
					vertices[at] = mapX(vertices[at]);
					vertices[at + 1] = mapY(vertices[at + 1]);
					at += 2;
				}
				replace(index + 2, NUMBERS, vertices);
			}
			if (end > tags.length) return;
			index = end;
		}
	}

	private function paints():Void
	{
		var start = -1;
		var shaderFill = false;
		final fillBegin:Array<Int> = [], fillEnd:Array<Int> = [], fillShader:Array<Bool> = [];
		var index = 0;
		final length = sourceTags.length;
		while (index + 1 < length && sourceTags[index] == STRING && sourceTags[index + 1] == NUMBER)
		{
			final name = sourceString(index);
			final count = sourceNumber(index + 1);
			final end = index + 2 + Std.int(count);
			if (end > length) return;
			if (name == "beginFill" || name == "beginTextureFill" || name == "beginGradientFill" || name == "endFill")
			{
				if (start >= 0)
				{
					fillBegin.push(start);
					fillEnd.push(index);
					fillShader.push(shaderFill);
				}
				start = -1;
				if (name == "beginTextureFill" && count == 2)
				{
					start = index;
					shaderFill = false;
				}
			}
			if (name == "beginFill" && count == 2)
			{
				// Shader fills use their captured first bitmap input on the software path. The edge flag the texture
				// fill takes is inserted with the fills below, last first, so the indices here stay the source's.
				if (sourceTags[index + 3] == TEXTURE)
				{
					replace(index, STRING, text("beginTextureFill"));
					replace(index + 2, TEXTURE, [sourceNumber(index + 3)]);
					replace(index + 3, NULL, []);
					start = index;
					shaderFill = true;
				}
				else
				{
					// Opaque or clear black, packed 0xRRGGBBAA; Flight reads the color alone.
					final opaque = sourceTags[index + 3] == BOOLEAN && sourceNumber(index + 3) != 0;
					replace(index + 2, NUMBER, [opaque ? 255 : 0]);
					replace(index + 3, NULL, []);
				}
			}
			if (name == "lineTextureStyle" && (count == 2 || count == 3))
			{
				var paint = bitmapStroke(index + 3, end);
				if (paint == null) paint = sourceTags[index + 3] == MATRIX ? sourceMatrix(index + 3) : [1.0, 0, 0, 1, 0, 0];
				paint[4] += strokeX;
				paint[5] += strokeY;
				replace(index + 3, MATRIX, paint);
				if (count == 3) replace(index + 4, NULL, []);
			}
			if (name == "drawPath" && count == 4 && start >= 0 && shaderFill && sourceTags[index + 5] == NUMBERS)
			{
				final quad = sourceNumbers(index + 5);
				if (quad.length >= 12)
				{
					final w = quad[2], h = quad[3], a = quad[4], b = quad[5], c = quad[6], d = quad[7];
					final tx = quad[8] + mapX(quad[10]), ty = quad[9] + mapY(quad[11]);
					final dx = a * w, dy = b * w, ex = c * h, ey = d * h;
					replace(index + 3, NUMBERS, [tx, ty, tx + dx, ty + dy, tx + dx + ex, ty + dy + ey, tx + ex, ty + ey, tx, ty]);
					if (tags[index + 5] == NUMBERS)
					{
						final values = mappedNumbers(index + 5);
						values[8] = tx;
						values[9] = ty;
						replace(index + 5, NUMBERS, values.slice(0, 10));
					}
				}
			}
			// A gradient fill is type, colors, ratios, matrix, spread, interpolation and focal point; a gradient
			// stroke leads with its thickness and ends with the five line options.
			final gradient = if (name == "beginGradientFill" && count == 7) index + 2 else if (name == "lineGradientStyle" && count == 13) index + 3 else -1;
			if (gradient >= 0)
			{
				// OpenFL's Cairo shape renderer pads linear and radial gradients for scale9 fills and strokes.
				replace(gradient + 4, STRING, text("pad"));
				final kind = sourceTags[gradient] == STRING ? sourceString(gradient) : null;
				if (kind == "radial")
				{
					final focal = sourceTags[gradient + 6] == NUMBER ? sourceNumber(gradient + 6) : 0.0;
					final radial = mapRadial(sourceTags[gradient + 3] == MATRIX ? sourceMatrix(gradient + 3) : [1.0, 0, 0, 1, 0, 0], focal);
					replace(gradient + 3, MATRIX, radial);
					replace(gradient + 6, NUMBER, [radialFocal]);
				}
				else if (kind == "linear")
				{
					replace(gradient + 3, MATRIX, mapLinear(sourceTags[gradient + 3] == MATRIX ? sourceMatrix(gradient + 3) : [1.0, 0, 0, 1, 0, 0]));
				}
			}
			index = end;
		}
		if (start >= 0)
		{
			fillBegin.push(start);
			fillEnd.push(index);
			fillShader.push(shaderFill);
		}
		var fill = fillBegin.length;
		while (fill-- > 0)
		{
			final begin = fillBegin[fill], end = fillEnd[fill];
			if (fillShader[fill])
			{
				final texture = textureIndex(begin + 3);
				if (texture >= 0) triangleUvs(begin + 4, end, truncate(width) / textureSizes[texture * 2], truncate(height) / textureSizes[texture * 2 + 1]);
				replace(begin + 1, NUMBER, [3]);
				tags.insert(begin + 4, BOOLEAN);
				slots.insert(begin + 4, -1);
				payloads.insert(begin + 4, [1]);
			}
			else
			{
				final paint = bitmapFill(begin, end);
				if (paint == null) continue;
				replace(begin + 1, NUMBER, [3]);
				replace(begin + 3, MATRIX, paint);
				// The native reference extends a nonrepeating scale9 paint at the edge.
				tags.insert(begin + 4, BOOLEAN);
				slots.insert(begin + 4, -1);
				payloads.insert(begin + 4, [1]);
			}
		}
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

	private var radialFocal = 0.0;

	private function mapRadial(matrix:Array<Float>, focal:Float):Array<Float>
	{
		final a = matrix[0], b = matrix[1], x = matrix[4], y = matrix[5];
		final centerX = mapX(x), centerY = mapY(y);
		final dx = a * GRADIENT_HALF, dy = b * GRADIENT_HALF;
		final radius = hypot(mapX(x + dx) - centerX, mapY(y + dy) - centerY);
		focal = Math.max(-1, Math.min(1, focal));
		final focusX = mapX(x + dx * focal) - centerX;
		final focusY = mapY(y + dy * focal) - centerY;
		final distance = hypot(focusX, focusY);
		// The reference uses a circle. Its axis points toward the remapped focus, which can
		// differ from the remapped radius endpoint when they straddle different grid bands.
		final scale = radius / GRADIENT_HALF;
		final na = distance > 0 ? focusX / distance * scale : scale;
		final nb = distance > 0 ? focusY / distance * scale : 0;
		radialFocal = radius > 0 ? distance / radius : 0;
		return [na, nb, -nb, na, centerX, centerY];
	}

	private function bitmapStroke(matrixIndex:Int, from:Int):Array<Float>
	{
		final path:flight.Path = flight.Path.createPath(-1);
		var index = from;
		final length = sourceTags.length;
		while (index + 1 < length && sourceTags[index] == STRING && sourceTags[index + 1] == NUMBER)
		{
			final name = sourceString(index);
			if (name == "lineStyle" || name == "endStroke" || name == "lineTextureStyle" || name == "lineGradientStyle") break;
			final end = index + 2 + Std.int(sourceNumber(index + 1));
			if (end > length)
			{
				flight.Path.freePathRef(path);
				return null;
			}
			appendGeometry(path, true, name, index);
			index = end;
		}
		// The reference tracks stroke endpoints when it measures the texture scale.
		final points = pathEndpoints(path);
		flight.Path.freePathRef(path);
		var left = Math.POSITIVE_INFINITY, top = Math.POSITIVE_INFINITY;
		var right = Math.NEGATIVE_INFINITY, bottom = Math.NEGATIVE_INFINITY;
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
		if (sourceTags[matrixIndex] != MATRIX) return [sx, 0, 0, sy, 0, 0];
		final m = sourceMatrix(matrixIndex);
		return [m[0] * sx, m[1] * sy, m[2] * sx, m[3] * sy, m[4] * sx, m[5] * sy];
	}

	private function bitmapFill(begin:Int, end:Int):Array<Float>
	{
		final texture = textureIndex(begin + 2);
		if (texture < 0) return null;
		final textureWidth = textureSizes[texture * 2], textureHeight = textureSizes[texture * 2 + 1];
		triangleUvs(begin + 4, end, truncate(width) / textureWidth, truncate(height) / textureHeight);
		final before = fillBounds(true, begin + 4, end);
		if (before == null) return null;
		final after = fillBounds(false, begin + 4, end);
		if (after == null) return null;
		final sx = after[2] / before[2];
		final sy = after[3] / before[3];
		// Keep the texture phase at the start of the fill when its extent changes.
		final dx = after[0] % (textureWidth * sx) - (before[0] % textureWidth) * sx;
		final dy = after[1] % (textureHeight * sy) - (before[1] % textureHeight) * sy;
		if (sourceTags[begin + 3] != MATRIX) return [sx, 0, 0, sy, dx, dy];
		final m = sourceMatrix(begin + 3);
		return [m[0] * sx, m[1] * sy, m[2] * sx, m[3] * sy, m[4] * sx + dx, m[5] * sy + dy];
	}

	// The command at `index` is a texture of the shared table with a size.
	private function textureIndex(index:Int):Int
	{
		if (index >= sourceTags.length || sourceTags[index] != TEXTURE) return -1;
		final texture = Std.int(sourceNumber(index));
		return textureSizes[texture * 2] > 0 && textureSizes[texture * 2 + 1] > 0 ? texture : -1;
	}

	private function triangleUvs(from:Int, to:Int, scaleU:Float, scaleV:Float):Void
	{
		var index = from;
		while (index + 1 < to && tags[index] == STRING && tags[index + 1] == NUMBER)
		{
			final end = index + 2 + Std.int(mappedNumber(index + 1));
			if (end > to) return;
			if (end - index == 6 && mappedString(index) == "drawTriangles" && tags[index + 2] == NUMBERS && tags[index + 4] == NUMBERS)
			{
				final vertices = mappedNumbersLength(index + 2);
				final uvt = mappedNumbers(index + 4);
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
					replace(index + 4, NUMBERS, uvt);
				}
			}
			index = end;
		}
	}

	/** Bounds `[x, y, width, height]` of the geometry commands in `[from, to)` through Flight's path bounds; null when empty. **/
	private function fillBounds(source:Bool, from:Int, to:Int):Array<Float>
	{
		final path:flight.Path = flight.Path.createPath(-1);
		final list = source ? sourceTags : tags;
		var index = from;
		while (index + 1 < to && list[index] == STRING && list[index + 1] == NUMBER)
		{
			final end = index + 2 + Std.int(source ? sourceNumber(index + 1) : mappedNumber(index + 1));
			if (end > to)
			{
				flight.Path.freePathRef(path);
				return null;
			}
			appendGeometry(path, source, source ? sourceString(index) : mappedString(index), index);
			index = end;
		}
		final rectangle = flight.Geometry.createRectangle(0, 0, 0, 0);
		final found = flight.Path.getPathBounds(path, rectangle);
		final bounds = [rectangle.x, rectangle.y, rectangle.width, rectangle.height];
		flight.Geometry.freeRectangle(rectangle);
		flight.Path.freePathRef(path);
		return found && bounds[2] > 0 && bounds[3] > 0 ? bounds : null;
	}

	// One geometry command into `path`: triangles from this remap's vertices, the rest through Flight's shape
	// geometry over the node's commands. The mapped node holds Flight's mapped geometry with the paints and
	// triangles of the source, and its indices match the mapped list until the edge flags are inserted.
	private function appendGeometry(path:flight.Path, source:Bool, name:String, index:Int):Void
	{
		if (name != "drawTriangles")
		{
			if (source && sourceCommands == null) sourceCommands = FlightRaw.getShapeCommands(cast sourceNode);
			if (!source && targetCommands == null) targetCommands = FlightRaw.getShapeCommands(cast targetNode);
			final commands = source ? sourceCommands : targetCommands;
			FlightRaw.appendShapeGeometryCommand(FlightRaw.fromNative(path), name, commands, index + 2);
			return;
		}
		final list = source ? sourceTags : tags;
		if (list[index + 2] != NUMBERS) return;
		final vertices = source ? sourceNumbers(index + 2) : mappedNumbers(index + 2);
		final indices = list[index + 3] == NUMBERS ? (source ? sourceNumbers(index + 3) : mappedNumbers(index + 3)) : null;
		final culling = list[index + 5] == STRING ? (source ? sourceString(index + 5) : mappedString(index + 5)) : null;
		final vertexCount = Std.int(vertices.length / 2);
		final count = indices == null ? vertexCount : indices.length;
		final polygon = arrays.reserve(48);
		var first = 0;
		while (first + 2 < count)
		{
			final a = offset(indices, first, vertexCount), b = offset(indices, first + 1, vertexCount), c = offset(indices, first + 2, vertexCount);
			first += 3;
			if (a < 0 || b < 0 || c < 0) continue;
			final area = (vertices[b] - vertices[a]) * (vertices[c + 1] - vertices[a + 1]) - (vertices[b + 1] - vertices[a + 1]) * (vertices[c] - vertices[a]);
			if (!Math.isFinite(area) || area == 0) continue;
			if (culling == "positive" && area > 0 || culling == "negative" && area < 0) continue;
			arrays.setDouble(0, vertices[a]);
			arrays.setDouble(8, vertices[a + 1]);
			arrays.setDouble(16, vertices[b]);
			arrays.setDouble(24, vertices[b + 1]);
			arrays.setDouble(32, vertices[c]);
			arrays.setDouble(40, vertices[c + 1]);
			flight.Path.appendPathPolygon(path, FlightRaw.toNative(polygon), 6);
		}
	}

	private static inline function offset(indices:Array<Float>, slot:Int, vertexCount:Int):Int
	{
		final vertex = indices == null ? slot : indices[slot];
		return vertex >= 0 && vertex == Math.ffloor(vertex) && vertex < vertexCount ? Std.int(vertex) * 2 : -1;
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

	// A replacement is stored as its wire payload: a number list gets its length first, as `text` gives a string.
	private function replace(index:Int, tag:Int, payload:Array<Float>):Void
	{
		if (index >= tags.length) return;
		tags[index] = tag;
		slots[index] = -1;
		payloads[index] = tag == NUMBERS ? ([payload.length] : Array<Float>).concat(payload) : payload;
	}

	// Token readers. A source token always reads `bytes`; a mapped one reads its replacement first.
	private inline function sourceNumber(index:Int):Float return bytes.getDouble(sourceSlots[index] * 8);

	private inline function mappedNumber(index:Int):Float
		return payloads[index] != null ? payloads[index][0] : bytes.getDouble(slots[index] * 8);

	private function sourceString(index:Int):String return readString(sourceSlots[index]);

	private function mappedString(index:Int):String
		return payloads[index] != null ? textOf(payloads[index]) : readString(slots[index]);

	// Command names repeat, so each distinct slot is decoded once per map.
	private final strings:Map<Int, String> = new Map();

	private function readString(slot:Int):String
	{
		final known = strings.get(slot);
		if (known != null) return known;
		final value = decodeString(slot);
		strings.set(slot, value);
		return value;
	}

	private function decodeString(slot:Int):String
	{
		final length = Std.int(bytes.getDouble(slot * 8));
		final text = new StringBuf();
		for (index in 0...length) text.addChar(Std.int(bytes.getDouble((slot + 1 + index) * 8)));
		return text.toString();
	}

	private function sourceNumbers(index:Int):Array<Float> return readNumbers(sourceSlots[index]);

	private function mappedNumbers(index:Int):Array<Float>
		return payloads[index] != null ? payloads[index].slice(1) : readNumbers(slots[index]);

	private function mappedNumbersLength(index:Int):Int
		return payloads[index] != null ? payloads[index].length - 1 : Std.int(bytes.getDouble(slots[index] * 8));

	private function readNumbers(slot:Int):Array<Float>
	{
		final length = Std.int(bytes.getDouble(slot * 8));
		return [for (index in 0...length) bytes.getDouble((slot + 1 + index) * 8)];
	}

	private function sourceMatrix(index:Int):Array<Float>
	{
		final slot = sourceSlots[index];
		return [for (at in 0...6) bytes.getDouble((slot + at) * 8)];
	}

	private static function text(value:String):Array<Float>
	{
		final payload:Array<Float> = [0];
		for (code in new haxe.iterators.StringIteratorUnicode(value)) payload.push(code);
		payload[0] = payload.length - 1;
		return payload;
	}

	private static function textOf(payload:Array<Float>):String
	{
		final text = new StringBuf();
		for (index in 1...payload.length) text.addChar(Std.int(payload[index]));
		return text.toString();
	}

	private function encode():Int
	{
		var size = 1 + tags.length;
		for (index in 0...tags.length) size += payloadSlots(index);
		final length = size * 8;
		if (output == null || output.length < length) output = Bytes.alloc(Std.int(Math.max(4096, length * 2)));
		output.setDouble(0, tags.length);
		var at = 1 + tags.length;
		for (index in 0...tags.length)
		{
			output.setDouble((1 + index) * 8, tags[index]);
			final count = payloadSlots(index);
			final payload = payloads[index];
			if (payload != null) for (value in 0...count) output.setDouble((at + value) * 8, payload[value]);
			else output.blit(at * 8, bytes, slots[index] * 8, count * 8);
			at += count;
		}
		return length;
	}

	private function payloadSlots(index:Int):Int
	{
		final payload = payloads[index];
		return switch (tags[index])
		{
			case NULL: 0;
			case BOOLEAN | NUMBER | TEXTURE: 1;
			case MATRIX: 6;
			case STRING | NUMBERS: payload != null ? payload.length : 1 + Std.int(bytes.getDouble(slots[index] * 8));
			default: 0;
		}
	}

	private function close():Void
	{
		if (sourceCommands != null) FlightRaw.vecShapeCommandTokenFree(sourceCommands);
		if (targetCommands != null) FlightRaw.vecShapeCommandTokenFree(targetCommands);
	}

	private static inline function truncate(value:Float):Float return value < 0 ? Math.fceil(value) : Math.ffloor(value);

	private static inline function hypot(x:Float, y:Float):Float return Math.sqrt(x * x + y * y);
}

#if cpp
@:include("openfl_desktop_graphics.h")
#end
private extern class Scale9Abi
{
	#if hl @:hlNative("flight", "openfl_desktop_graphics_scale9_export") #else @:native("openfl_desktop_graphics_scale9_export") #end
	static function export(target:DisplayNode, source:DisplayNode, grid:flight.Rectangle, bounds:flight.Rectangle, scaleX:Float, scaleY:Float,
		out:BufferData, capacity:Int):Int;

	#if hl @:hlNative("flight", "openfl_desktop_graphics_scale9_import") #else @:native("openfl_desktop_graphics_scale9_import") #end
	static function importCommands(target:DisplayNode, source:DisplayNode, bytes:BufferData, length:Int):Bool;
}
#end
