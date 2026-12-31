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
		// Cairo's coverage, so edges match stock's svg.n to the level
		TorCoverage.render(polygons, evenOdd, width, height, (x, y, alpha) -> blend(x, y, alpha / 255, paint));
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
		// The path holds x, y and a curve tangent (NaN off curves) a point. Points at one position form a vertex with the
		// tangent it arrives with (its first point's) and the one it leaves with (its last point's)
		final xs:Array<Float> = [], ys:Array<Float> = [], inX:Array<Float> = [], inY:Array<Float> = [], outX:Array<Float> = [],
			outY:Array<Float> = [];
		for (i in 0...path.length >> 2)
		{
			final x = path[i * 4], y = path[i * 4 + 1], tx = path[i * 4 + 2], ty = path[i * 4 + 3];
			final n = xs.length;
			if (n > 0 && Math.abs(xs[n - 1] - x) < 1e-9 && Math.abs(ys[n - 1] - y) < 1e-9)
			{
				if (!Math.isNaN(tx))
				{
					outX[n - 1] = tx;
					outY[n - 1] = ty;
					if (Math.isNaN(inX[n - 1]))
					{
						inX[n - 1] = tx;
						inY[n - 1] = ty;
					}
				}
				continue;
			}
			xs.push(x);
			ys.push(y);
			inX.push(tx);
			inY.push(ty);
			outX.push(tx);
			outY.push(ty);
		}
		final count = xs.length;
		final half = line.width / 2;
		final polygons:Array<Array<Float>> = [];
		if (count < 2)
		{
			if (count == 1 && line.caps == ROUND) polygons.push(circle(xs[0], ys[0], half));
			return polygons;
		}
		// Unit directions each vertex arrives and leaves with: its curve tangent, else the chord
		final chord = (i:Int) -> {
			final dx = xs[i + 1] - xs[i], dy = ys[i + 1] - ys[i];
			final l = Math.sqrt(dx * dx + dy * dy);
			[dx / l, dy / l];
		};
		final unit = (x:Float, y:Float) -> {
			final l = Math.sqrt(x * x + y * y);
			[x / l, y / l];
		};
		final leaving = [for (i in 0...count) i < count - 1 ? (Math.isNaN(outX[i]) ? chord(i) : unit(outX[i], outY[i])) : null];
		final arriving = [for (i in 0...count) i > 0 ? (Math.isNaN(inX[i]) ? chord(i - 1) : unit(inX[i], inY[i])) : null];
		for (i in 0...count - 1)
		{
			var x0 = xs[i], y0 = ys[i], x1 = xs[i + 1], y1 = ys[i + 1];
			final u = chord(i);
			// Off curves the quad is the segment's; on one, each end is offset along its own normal, as Cairo's stroker
			// offsets the flattened points of a curve
			var n0 = Math.isNaN(outX[i]) || Math.isNaN(inX[i + 1]) ? u : leaving[i];
			var n1 = Math.isNaN(outX[i]) || Math.isNaN(inX[i + 1]) ? u : arriving[i + 1];
			if (line.caps == SQUARE)
			{
				if (i == 0)
				{
					x0 -= n0[0] * half;
					y0 -= n0[1] * half;
				}
				if (i == count - 2)
				{
					x1 += n1[0] * half;
					y1 += n1[1] * half;
				}
			}
			polygons.push(oriented([x0 - n0[1] * half, y0 + n0[0] * half, x1 - n1[1] * half, y1 + n1[0] * half,
				x1 + n1[1] * half, y1 - n1[0] * half, x0 + n0[1] * half, y0 - n0[0] * half]));
		}
		// A path that returns to its first point is still two ends with caps, as OpenFL's Cairo stroke draws it: only
		// the corners between its segments are joined
		if (line.caps == ROUND)
		{
			polygons.push(circle(xs[0], ys[0], half));
			polygons.push(circle(xs[count - 1], ys[count - 1], half));
		}
		// Cairo's stroker fans a curve's turn only where it is sharper than its cusp tolerance (round, tolerance 0.1)
		var cusp = 1 - 0.1 / half;
		cusp = cusp * cusp * 2 - 1;
		for (i in 1...count - 1)
		{
			final a = arriving[i], b = leaving[i];
			final within = !Math.isNaN(inX[i]) && inX[i] == outX[i] && inY[i] == outY[i];
			if (within)
			{
				// The previous point's tangent against this one's, as spline_to compares the faces
				final previous = Math.isNaN(outX[i - 1]) ? a : leaving[i - 1];
				if (previous[0] * a[0] + previous[1] * a[1] < cusp) polygons.push(circle(xs[i], ys[i], half));
				continue;
			}
			switch (line.joints)
			{
				case ROUND:
					polygons.push(circle(xs[i], ys[i], half));
				default:
					polygons.push(join(xs[i] - a[0], ys[i] - a[1], xs[i], ys[i], xs[i] + b[0], ys[i] + b[1], half,
						line.joints == MITER ? line.miterLimit : 0));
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

	// Cairo's pen (cairo-pen.c), which its stroker draws round caps and joins from: as many vertices as the tolerance
	// (0.1) needs (_cairo_pen_vertices_needed), at angles 2 pi i / n from the x axis, each offset in 24.8 fixed point
	static function circle(x:Float, y:Float, radius:Float):Array<Float>
	{
		var steps:Int;
		final tolerance = 0.1;
		if (tolerance >= 4 * radius) steps = 1;
		else if (tolerance >= radius) steps = 4;
		else
		{
			final divisor = Math.acos(1 - tolerance / radius);
			steps = divisor == 0 ? 4 : Math.ceil(2 * Math.PI / divisor);
			if (steps % 2 == 1) steps++;
			if (steps < 4) steps = 4;
		}
		if (steps < 3) return [];
		final points:Array<Float> = [];
		for (i in 0...steps)
		{
			final theta = 2 * Math.PI * i / steps;
			points.push(x + Math.round(radius * Math.cos(theta) * 256) / 256);
			points.push(y + Math.round(radius * Math.sin(theta) * 256) / 256);
		}
		return oriented(points);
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
