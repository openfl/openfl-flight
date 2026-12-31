package openfl.display;

import openfl.display.Graphics.RasterItem;
import openfl.display.Graphics.RasterLine;
import openfl.display.Graphics.RasterPaint;
import openfl.display.Graphics.RasterStop;

/**
	A premultiplied RGBA float canvas that draws recorded Graphics: anti-aliased polygon fills (16 sub-rows per
	pixel, exact horizontal coverage), solid and gradient paint (linear, radial with a focal point, pad, reflect and
	repeat), and strokes built as polygons (segment quads, round, miter and bevel joins, round and square caps)
	filled non-zero so their pieces join without overlap.
**/
class RasterCanvas
{
	static inline var SUB = 16;

	public final width:Int;
	public final height:Int;
	public final pixels:haxe.ds.Vector<Float>;

	public function new(width:Int, height:Int, color:Int = 0, alpha:Float = 0)
	{
		this.width = width;
		this.height = height;
		pixels = new haxe.ds.Vector(width * height * 4);
		final r = ((color >> 16) & 0xFF) / 255 * alpha, g = ((color >> 8) & 0xFF) / 255 * alpha, b = (color & 0xFF) / 255 * alpha;
		for (i in 0...width * height)
		{
			pixels[i * 4] = r;
			pixels[i * 4 + 1] = g;
			pixels[i * 4 + 2] = b;
			pixels[i * 4 + 3] = alpha;
		}
	}

	public function drawGraphics(graphics:Graphics):Void
	{
		graphics.flush();
		for (item in graphics.items)
		{
			switch (item)
			{
				case Fill(paint, paths):
					fillPolygons(paths, true, paint);
				case Stroke(line, path):
					fillPolygons(strokePolygons(line, path), false, line.paint);
			}
		}
	}

	/** RGBA bytes, unpremultiplied **/
	public function toRGBA():haxe.io.Bytes
	{
		final out = haxe.io.Bytes.alloc(width * height * 4);
		for (i in 0...width * height)
		{
			final a = pixels[i * 4 + 3];
			if (a <= 0)
			{
				// Fully transparent pixels are written as 0, as svg.n's PNG has them
				for (c in 0...4)
					out.set(i * 4 + c, 0);
				continue;
			}
			for (c in 0...3)
				out.set(i * 4 + c, byte(pixels[i * 4 + c] / a));
			out.set(i * 4 + 3, byte(a));
		}
		return out;
	}

	static inline function byte(value:Float):Int return Std.int(Math.max(0, Math.min(255, Math.round(value * 255))));

	function fillPolygons(polygons:Array<Array<Float>>, evenOdd:Bool, paint:RasterPaint):Void
	{
		var minY = Math.POSITIVE_INFINITY, maxY = Math.NEGATIVE_INFINITY;
		final edges:Array<Edge> = [];
		for (polygon in polygons)
		{
			final count = polygon.length >> 1;
			if (count < 2) continue;
			for (i in 0...count)
			{
				final x0 = polygon[i * 2], y0 = polygon[i * 2 + 1];
				final j = (i + 1) % count;
				final x1 = polygon[j * 2], y1 = polygon[j * 2 + 1];
				if (y0 == y1) continue;
				edges.push(y0 < y1 ? {x0: x0, y0: y0, x1: x1, y1: y1, dir: 1} : {x0: x1, y0: y1, x1: x0, y1: y0, dir: -1});
				minY = Math.min(minY, Math.min(y0, y1));
				maxY = Math.max(maxY, Math.max(y0, y1));
			}
		}
		if (edges.length == 0) return;
		final rowStart = Std.int(Math.max(0, Math.floor(minY)));
		final rowEnd = Std.int(Math.min(height, Math.ceil(maxY)));
		final coverage = new haxe.ds.Vector<Float>(width + 1);
		final crossings:Array<{x:Float, dir:Int}> = [];
		for (row in rowStart...rowEnd)
		{
			for (i in 0...width + 1)
				coverage[i] = 0;
			var touched = false;
			for (sub in 0...SUB)
			{
				final sy = row + (sub + 0.5) / SUB;
				crossings.resize(0);
				for (edge in edges)
				{
					if (sy < edge.y0 || sy >= edge.y1) continue;
					crossings.push({x: edge.x0 + (sy - edge.y0) / (edge.y1 - edge.y0) * (edge.x1 - edge.x0), dir: edge.dir});
				}
				if (crossings.length < 2) continue;
				crossings.sort((a, b) -> a.x < b.x ? -1 : a.x > b.x ? 1 : 0);
				var winding = 0;
				for (i in 0...crossings.length - 1)
				{
					winding += evenOdd ? 1 : crossings[i].dir;
					final inside = evenOdd ? (winding & 1) == 1 : winding != 0;
					if (!inside) continue;
					final from = Math.max(0, crossings[i].x), to = Math.min(width, crossings[i + 1].x);
					if (to <= from) continue;
					touched = true;
					addSpan(coverage, from, to, 1 / SUB);
				}
			}
			if (!touched) continue;
			for (x in 0...width)
			{
				final cover = Math.min(1, coverage[x]);
				if (cover <= 0) continue;
				blend(x, row, cover, paint);
			}
		}
	}

	static function addSpan(coverage:haxe.ds.Vector<Float>, from:Float, to:Float, weight:Float):Void
	{
		final first = Std.int(Math.floor(from)), last = Std.int(Math.floor(to));
		if (first == last)
		{
			coverage[first] += (to - from) * weight;
			return;
		}
		coverage[first] += (first + 1 - from) * weight;
		for (x in first + 1...last)
			coverage[x] += weight;
		if (last < coverage.length) coverage[last] += (to - last) * weight;
	}

	function blend(x:Int, y:Int, cover:Float, paint:RasterPaint):Void
	{
		var r:Float, g:Float, b:Float, a:Float;
		switch (paint)
		{
			case Solid(color, alpha):
				a = alpha;
				r = ((color >> 16) & 0xFF) / 255;
				g = ((color >> 8) & 0xFF) / 255;
				b = (color & 0xFF) / 255;
			case Gradient(radial, stops, inverse, spread, focal):
				final px = x + 0.5, py = y + 0.5;
				final gx = inverse.a * px + inverse.c * py + inverse.tx, gy = inverse.b * px + inverse.d * py + inverse.ty;
				var t:Float;
				if (radial)
				{
					final ux = gx / 819.2, uy = gy / 819.2;
					if (focal == 0) t = Math.sqrt(ux * ux + uy * uy);
					else
					{
						final dx = ux - focal, dy = uy;
						final k = 1 - focal * focal;
						t = (focal * dx + Math.sqrt(focal * focal * dx * dx + k * (dx * dx + dy * dy))) / k;
					}
				}
				else t = (gx + 819.2) / 1638.4;
				t = spreadT(t, spread);
				final color = sample(stops, t);
				r = color[0];
				g = color[1];
				b = color[2];
				a = color[3];
		}
		final sa = a * cover;
		if (sa <= 0) return;
		final i = (y * width + x) * 4;
		final keep = 1 - sa;
		pixels[i] = r * sa + pixels[i] * keep;
		pixels[i + 1] = g * sa + pixels[i + 1] * keep;
		pixels[i + 2] = b * sa + pixels[i + 2] * keep;
		pixels[i + 3] = sa + pixels[i + 3] * keep;
	}

	static function spreadT(t:Float, spread:SpreadMethod):Float
	{
		return switch (spread)
		{
			case REPEAT: t - Math.floor(t);
			case REFLECT:
				final m = t - 2 * Math.floor(t / 2);
				m > 1 ? 2 - m : m;
			default: Math.max(0, Math.min(1, t));
		};
	}

	static function sample(stops:Array<RasterStop>, t:Float):Array<Float>
	{
		if (stops.length == 0) return [0, 0, 0, 0];
		var lo = stops[0], hi = stops[stops.length - 1];
		if (t <= lo.ratio) hi = lo;
		else if (t >= hi.ratio) lo = hi;
		else
			for (i in 0...stops.length - 1)
				if (t >= stops[i].ratio && t <= stops[i + 1].ratio)
				{
					lo = stops[i];
					hi = stops[i + 1];
					break;
				}
		final f = hi.ratio > lo.ratio ? (t - lo.ratio) / (hi.ratio - lo.ratio) : 0.0;
		final channel = (shift:Int) -> (((lo.color >> shift) & 0xFF) * (1 - f) + ((hi.color >> shift) & 0xFF) * f) / 255;
		return [channel(16), channel(8), channel(0), lo.alpha * (1 - f) + hi.alpha * f];
	}

	static function strokePolygons(line:RasterLine, path:Array<Float>):Array<Array<Float>>
	{
		final points:Array<Float> = [];
		for (i in 0...path.length >> 1)
		{
			final x = path[i * 2], y = path[i * 2 + 1];
			final n = points.length;
			if (n >= 2 && Math.abs(points[n - 2] - x) < 1e-9 && Math.abs(points[n - 1] - y) < 1e-9) continue;
			points.push(x);
			points.push(y);
		}
		final count = points.length >> 1;
		final half = line.width / 2;
		final polygons:Array<Array<Float>> = [];
		if (count < 2)
		{
			if (count == 1 && line.caps == ROUND) polygons.push(circle(points[0], points[1], half));
			return polygons;
		}
		// A path that returns to its first point is still two ends with caps, as OpenFL's Cairo stroke draws it: only
		// the corners between its segments are joined
		final closed = false;
		for (i in 0...count - 1)
		{
			var x0 = points[i * 2], y0 = points[i * 2 + 1], x1 = points[i * 2 + 2], y1 = points[i * 2 + 3];
			final length = Math.sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0));
			final ux = (x1 - x0) / length, uy = (y1 - y0) / length;
			if (!closed && line.caps == SQUARE)
			{
				if (i == 0)
				{
					x0 -= ux * half;
					y0 -= uy * half;
				}
				if (i == count - 2)
				{
					x1 += ux * half;
					y1 += uy * half;
				}
			}
			final nx = -uy * half, ny = ux * half;
			polygons.push(oriented([x0 + nx, y0 + ny, x1 + nx, y1 + ny, x1 - nx, y1 - ny, x0 - nx, y0 - ny]));
		}
		if (!closed && line.caps == ROUND)
		{
			polygons.push(circle(points[0], points[1], half));
			polygons.push(circle(points[(count - 1) * 2], points[(count - 1) * 2 + 1], half));
		}
		final joinStart = closed ? 0 : 1;
		for (i in joinStart...count - 1)
		{
			final prev = i == 0 ? count - 2 : i - 1;
			final x = points[i * 2], y = points[i * 2 + 1];
			switch (line.joints)
			{
				case ROUND:
					polygons.push(circle(x, y, half));
				default:
					final ax = points[prev * 2], ay = points[prev * 2 + 1], bx = points[i * 2 + 2], by = points[i * 2 + 3];
					polygons.push(join(ax, ay, x, y, bx, by, half, line.joints == MITER ? line.miterLimit : 0));
			}
		}
		return polygons;
	}

	// The wedge between two segments' outer edges at (x, y): bevelled, or mitred within the limit
	static function join(ax:Float, ay:Float, x:Float, y:Float, bx:Float, by:Float, half:Float, miterLimit:Float):Array<Float>
	{
		var l1 = Math.sqrt((x - ax) * (x - ax) + (y - ay) * (y - ay)), l2 = Math.sqrt((bx - x) * (bx - x) + (by - y) * (by - y));
		if (l1 == 0 || l2 == 0) return [];
		final u1x = (x - ax) / l1, u1y = (y - ay) / l1, u2x = (bx - x) / l2, u2y = (by - y) / l2;
		final cross = u1x * u2y - u1y * u2x;
		final side = cross > 0 ? -1.0 : 1.0;
		final p1x = x - u1y * half * side, p1y = y + u1x * half * side;
		final p2x = x - u2y * half * side, p2y = y + u2x * half * side;
		final wedge = [x, y, p1x, p1y];
		if (miterLimit > 0)
		{
			final cosine = u1x * u2x + u1y * u2y;
			final miter = 1 / Math.sqrt(Math.max(1e-12, (1 + cosine) / 2));
			if (miter <= miterLimit)
			{
				final mx = u1x - u2x, my = u1y - u2y;
				final ml = Math.sqrt(mx * mx + my * my);
				if (ml > 0)
				{
					final bisx = -(u2x - u1x) / ml * -1, bisy = -(u2y - u1y) / ml * -1;
					final dist = half * miter;
					final sideX = (p1x + p2x) / 2 - x, sideY = (p1y + p2y) / 2 - y;
					final sl = Math.sqrt(sideX * sideX + sideY * sideY);
					if (sl > 0)
					{
						wedge.push(x + sideX / sl * dist);
						wedge.push(y + sideY / sl * dist);
					}
					else
					{
						wedge.push(x + bisx * dist);
						wedge.push(y + bisy * dist);
					}
				}
			}
		}
		wedge.push(p2x);
		wedge.push(p2y);
		return oriented(wedge);
	}

	static function circle(x:Float, y:Float, radius:Float):Array<Float>
	{
		final steps = Std.int(Math.max(12, Math.min(64, radius * 4)));
		return oriented([for (i in 0...steps * 2) i % 2 == 0 ? x + Math.cos(Math.PI * 2 * (i >> 1) / steps) * radius : y + Math.sin(Math.PI * 2 * (i >> 1) / steps) * radius]);
	}

	// Counter-clockwise in screen space, so non-zero filling unites the pieces
	static function oriented(polygon:Array<Float>):Array<Float>
	{
		var area = 0.0;
		final count = polygon.length >> 1;
		for (i in 0...count)
		{
			final j = (i + 1) % count;
			area += polygon[i * 2] * polygon[j * 2 + 1] - polygon[j * 2] * polygon[i * 2 + 1];
		}
		if (area >= 0) return polygon;
		final out:Array<Float> = [];
		var i = count - 1;
		while (i >= 0)
		{
			out.push(polygon[i * 2]);
			out.push(polygon[i * 2 + 1]);
			i--;
		}
		return out;
	}
}

private typedef Edge =
{
	x0:Float,
	y0:Float,
	x1:Float,
	y1:Float,
	dir:Int
}
