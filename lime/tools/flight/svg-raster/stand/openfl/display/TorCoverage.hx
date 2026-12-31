package openfl.display;

/**
	Cairo's anti-aliasing coverage, as stock Lime's svg.n gets it: a port of cairo-tor-scan-converter.c (Cairo 1.18, the
	glitter scan converter its image backend uses for every antialias mode but NONE and FAST), so an icon's edges have
	stock's coverage to the level. Coordinates are 24.8 fixed point; each pixel row is 15 sub-rows sampled at their
	centres with 1/256 pixel crossings, or, where no edge starts, ends or crosses another within the row, one exact
	analytic row (full_row). Coverage areas are in units of 2 * 256 * 15 a pixel and map to 0-255 as GRID_AREA_TO_ALPHA.
	The C's int64 arithmetic is kept in doubles (exact: every product here stays well under 2^53), with its truncating
	division and remainder.
**/
class TorCoverage
{
	static inline final GRID_X = 256;
	static inline final GRID_Y = 15;
	static inline final INPUT_BITS = 8;
	static inline final INT_MAX = 2147483647;

	/**
		Calls `emit(x, y, alpha)` for every pixel of a width x height surface the polygons (pixel coordinates, closed,
		x, y pairs) cover, alpha 1-255; `evenOdd` picks Cairo's even-odd rule, otherwise winding (non-zero).
	**/
	public static function render(polygons:Array<Array<Float>>, evenOdd:Bool, width:Int, height:Int, emit:(x:Int, y:Int, alpha:Int) -> Void):Void
	{
		final mask = evenOdd ? 1 : -1;
		final ymin = 0, ymax = height * GRID_Y;
		final rows = height;
		final buckets:Array<Array<TorEdge>> = [for (_ in 0...rows) []];
		var any = false;
		for (polygon in polygons)
		{
			final count = polygon.length >> 1;
			if (count < 2) continue;
			for (i in 0...count)
			{
				final j = (i + 1) % count;
				final edge = makeEdge(fixed(polygon[i * 2]), fixed(polygon[i * 2 + 1]), fixed(polygon[j * 2]), fixed(polygon[j * 2 + 1]), ymin, ymax);
				if (edge == null) continue;
				buckets[Std.int((edge.ytop - ymin) / GRID_Y)].push(edge);
				any = true;
			}
		}
		if (!any) return;

		var active:Array<TorEdge> = [];
		var minHeight = 0;
		var isVertical = true;
		final cells = new Map<Int, TorCell>();
		final subBuckets:Array<Array<TorEdge>> = [for (_ in 0...GRID_Y) []];
		var i = 0;
		while (i < rows)
		{
			var j = i + 1;
			var doFullRow = false;
			// polygon_fill_buckets
			final rowY = (i + Std.int(ymin / GRID_Y)) * GRID_Y;
			var maxSub = 0;
			for (s in subBuckets)
				s.resize(0);
			// Cairo's bucket lists are built by prepending, so each sub-row's edges arrive in reverse
			var k = buckets[i].length - 1;
			while (k >= 0)
			{
				final edge = buckets[i][k];
				final sub = edge.ytop - rowY;
				subBuckets[sub].unshift(edge);
				if (edge.heightLeft < minHeight) minHeight = edge.heightLeft;
				isVertical = isVertical && edge.dy == 0;
				if (sub > maxSub) maxSub = sub;
				k--;
			}
			if (maxSub == 0)
			{
				if (subBuckets[0].length > 0)
				{
					active = merge(active, subBuckets[0]);
					subBuckets[0].resize(0);
				}
				if (active.length == 0)
				{
					minHeight = INT_MAX;
					isVertical = true;
					while (j < rows && buckets[j].length == 0)
						j++;
					i = j;
					continue;
				}
				// can_do_full_row
				if (minHeight <= 0)
				{
					var least = INT_MAX;
					var vertical = true;
					for (edge in active)
					{
						if (edge.heightLeft < least) least = edge.heightLeft;
						vertical = vertical && edge.dy == 0;
					}
					isVertical = vertical;
					minHeight = least;
				}
				doFullRow = minHeight >= GRID_Y && noCrossings(active);
			}
			cells.clear();
			if (doFullRow)
			{
				fullRow(active, cells, mask);
				active = [for (edge in active) if (edge.heightLeft > 0) edge];
				if (isVertical)
				{
					while (j < rows && buckets[j].length == 0 && minHeight >= 2 * GRID_Y)
					{
						minHeight -= GRID_Y;
						j++;
					}
					if (j != i + 1)
					{
						final count = (j - (i + 1)) * GRID_Y;
						for (edge in active)
							edge.heightLeft -= count;
						active = [for (edge in active) if (edge.heightLeft > 0) edge];
						// step_edges marks min_height for recomputing when an edge ends
					}
				}
			}
			else
			{
				for (sub in 0...GRID_Y)
				{
					if (subBuckets[sub].length > 0) active = merge(active, subBuckets[sub]);
					active = subRow(active, cells, mask);
				}
				minHeight = -1;
			}
			// blit_a8, for the rows this step covers
			blit(cells, width, i, j, emit);
			minHeight -= GRID_Y;
			i = j;
		}
	}

	// _cairo_fixed_from_double
	static inline function fixed(value:Float):Int return Math.round(value * 256);

	// INPUT_TO_GRID_general for GRID_Y 15: (15 * in + 128) >> 8, floored
	static inline function inputToGridY(value:Int):Int return Math.floor((GRID_Y * value + (1 << (INPUT_BITS - 1))) / (1 << INPUT_BITS));

	// polygon_add_edge, for the edge from (x1, y1) to (x2, y2) as cairo_polygon_t keeps it (top first, dir the way it ran)
	static function makeEdge(x1:Int, y1:Int, x2:Int, y2:Int, ymin:Int, ymax:Int):Null<TorEdge>
	{
		if (y1 == y2) return null;
		var dir = 1;
		if (y1 > y2)
		{
			final tx = x1, ty = y1;
			x1 = x2;
			y1 = y2;
			x2 = tx;
			y2 = ty;
			dir = -1;
		}
		var ytop = inputToGridY(y1);
		if (ytop < ymin) ytop = ymin;
		var ybot = inputToGridY(y2);
		if (ybot > ymax) ybot = ymax;
		if (ybot <= ytop) return null;
		final e = new TorEdge();
		e.ytop = ytop;
		e.heightLeft = ybot - ytop;
		e.dir = dir;
		if (x2 == x1)
		{
			e.cell = x1;
			e.xq = x1;
			e.xr = 0;
			e.dy = 0;
			return e;
		}
		final ex:Float = (x2 - x1) * 1.0 * GRID_X;
		final ey:Float = (y2 - y1) * 1.0 * GRID_Y * (2 << INPUT_BITS);
		var q = div(ex * (2 << INPUT_BITS), ey);
		e.dxdyq = q;
		e.dxdyr = ex * (2 << INPUT_BITS) - q * ey;
		var tmp:Float = (2.0 * ytop + 1) * (1 << INPUT_BITS);
		tmp -= y1 * 1.0 * GRID_Y * 2;
		tmp *= ex;
		q = div(tmp, ey);
		e.xq = q + x1;
		e.xr = tmp - q * ey;
		if (e.xr < 0)
		{
			e.xq--;
			e.xr += ey;
		}
		else if (e.xr >= ey)
		{
			e.xq++;
			e.xr -= ey;
		}
		if (e.heightLeft >= GRID_Y)
		{
			tmp = ex * (2 * GRID_Y << INPUT_BITS);
			q = div(tmp, ey);
			e.fullq = q;
			e.fullr = tmp - q * ey;
		}
		e.dy = ey;
		e.cell = Std.int(e.xq + (e.xr >= div(ey, 2) ? 1 : 0));
		return e;
	}

	// C's integer division: truncated towards zero
	static inline function div(a:Float, b:Float):Float
	{
		final q = a / b;
		var t = q < 0 ? Math.ceil(q) : Math.floor(q);
		// Guard the double quotient's last bit: the remainder must lie within (-|b|, |b|) with a's sign
		final r = a - t * b;
		if (a >= 0 && r < 0) t += b > 0 ? -1 : 1;
		else if (a >= 0 && r >= Math.abs(b)) t += b > 0 ? 1 : -1;
		else if (a < 0 && r > 0) t += b > 0 ? 1 : -1;
		else if (a < 0 && r <= -Math.abs(b)) t += b > 0 ? -1 : 1;
		return t;
	}

	// merge_unsorted_edges: the new edges sorted by cell, merged after equal cells already active
	static function merge(active:Array<TorEdge>, added:Array<TorEdge>):Array<TorEdge>
	{
		final sorted = stableSort(added.copy());
		final out:Array<TorEdge> = [];
		var a = 0, b = 0;
		while (a < active.length || b < sorted.length)
		{
			if (b >= sorted.length || (a < active.length && active[a].cell <= sorted[b].cell)) out.push(active[a++]);
			else out.push(sorted[b++]);
		}
		return out;
	}

	static function stableSort(edges:Array<TorEdge>):Array<TorEdge>
	{
		final indexed = [for (i in 0...edges.length) {edge: edges[i], index: i}];
		indexed.sort((p, q) -> p.edge.cell != q.edge.cell ? (p.edge.cell < q.edge.cell ? -1 : 1) : p.index - q.index);
		return [for (p in indexed) p.edge];
	}

	// can_do_full_row's check that a full step keeps the edges in order
	static function noCrossings(active:Array<TorEdge>):Bool
	{
		var prev = -INT_MAX - 1;
		for (e in active)
		{
			var cell:Int;
			if (e.dy != 0)
			{
				var xq = e.xq + e.fullq, xr = e.xr + e.fullr;
				if (xr < 0)
				{
					xq--;
					xr += e.dy;
				}
				else if (xr >= e.dy)
				{
					xq++;
					xr -= e.dy;
				}
				cell = Std.int(xq + (xr >= div(e.dy, 2) ? 1 : 0));
			}
			else cell = e.cell;
			if (cell < prev) return false;
			prev = cell;
		}
		return true;
	}

	static function step(e:TorEdge):Void
	{
		if (e.dy == 0) return;
		e.xq += e.dxdyq;
		e.xr += e.dxdyr;
		if (e.xr < 0)
		{
			e.xq--;
			e.xr += e.dy;
		}
		else if (e.xr >= e.dy)
		{
			e.xq++;
			e.xr -= e.dy;
		}
		e.cell = Std.int(e.xq + (e.xr >= div(e.dy, 2) ? 1 : 0));
	}

	static function fullStep(e:TorEdge):Void
	{
		if (e.dy == 0) return;
		e.xq += e.fullq;
		e.xr += e.fullr;
		if (e.xr < 0)
		{
			e.xq--;
			e.xr += e.dy;
		}
		else if (e.xr >= e.dy)
		{
			e.xq++;
			e.xr -= e.dy;
		}
		e.cell = Std.int(e.xq + (e.xr >= div(e.dy, 2) ? 1 : 0));
	}

	static function cell(cells:Map<Int, TorCell>, x:Int):TorCell
	{
		var c = cells.get(x);
		if (c == null)
		{
			c = new TorCell();
			cells.set(x, c);
		}
		return c;
	}

	// cell_list_add_subspan
	static function addSubspan(cells:Map<Int, TorCell>, x1:Int, x2:Int):Void
	{
		if (x1 == x2) return;
		final ix1 = x1 >> 8, fx1 = x1 & 255, ix2 = x2 >> 8, fx2 = x2 & 255;
		if (ix1 != ix2)
		{
			final c1 = cell(cells, ix1);
			c1.uncovered += 2 * fx1;
			c1.height++;
			final c2 = cell(cells, ix2);
			c2.uncovered -= 2 * fx2;
			c2.height--;
		}
		else cell(cells, ix1).uncovered += 2 * (fx1 - fx2);
	}

	// sub_row: one sub-row's spans at the edges' current crossings, then each edge steps to the next sub-row
	static function subRow(active:Array<TorEdge>, cells:Map<Int, TorCell>, mask:Int):Array<TorEdge>
	{
		var xstart:Null<Int> = null;
		var winding = 0;
		final kept:Array<TorEdge> = [];
		for (k in 0...active.length)
		{
			final edge = active[k];
			final next = k + 1 < active.length ? active[k + 1].cell : INT_MAX;
			final xend = edge.cell;
			if (--edge.heightLeft > 0)
			{
				step(edge);
				kept.push(edge);
			}
			winding += edge.dir;
			if ((winding & mask) == 0)
			{
				if (next != xend)
				{
					if (xstart != null) addSubspan(cells, xstart, xend);
					xstart = null;
				}
			}
			else if (xstart == null) xstart = xend;
		}
		return stableSort(kept);
	}

	// full_row: the exact area each span's left and right edges sweep across the row
	static function fullRow(active:Array<TorEdge>, cells:Map<Int, TorCell>, mask:Int):Void
	{
		var k = 0;
		while (k < active.length)
		{
			final left = active[k];
			left.heightLeft -= GRID_Y;
			var winding = left.dir;
			var r = k + 1;
			while (true)
			{
				final right = active[r];
				right.heightLeft -= GRID_Y;
				winding += right.dir;
				final nextCell = r + 1 < active.length ? active[r + 1].cell : INT_MAX;
				if ((winding & mask) == 0 && nextCell != right.cell) break;
				fullStep(right);
				r++;
			}
			renderEdge(cells, left, 1);
			renderEdge(cells, active[r], -1);
			k = r + 1;
		}
	}

	// cell_list_render_edge
	static function renderEdge(cells:Map<Int, TorCell>, edge:TorEdge, sign:Int):Void
	{
		var x1q = edge.xq, x1r = edge.xr;
		fullStep(edge);
		var x2q = edge.xq, x2r = edge.xr;
		if (edge.dy != 0)
		{
			// Step back from the sample location (half a sub-row) to the pixel origin
			x1q -= div(edge.dxdyq, 2);
			x1r -= div(edge.dxdyr, 2);
			if (x1r < 0)
			{
				x1q--;
				x1r += edge.dy;
			}
			else if (x1r >= edge.dy)
			{
				x1q++;
				x1r -= edge.dy;
			}
			x2q -= div(edge.dxdyq, 2);
			x2r -= div(edge.dxdyr, 2);
			if (x2r < 0)
			{
				x2q--;
				x2r += edge.dy;
			}
			else if (x2r >= edge.dy)
			{
				x2q++;
				x2r -= edge.dy;
			}
		}
		var ix1 = Std.int(Math.floor(x1q / GRID_X)), fx1 = Std.int(x1q - ix1 * GRID_X);
		var ix2 = Std.int(Math.floor(x2q / GRID_X)), fx2 = Std.int(x2q - ix2 * GRID_X);
		if (ix1 == ix2)
		{
			final c = cell(cells, ix1);
			c.height += sign * GRID_Y;
			c.uncovered += sign * (fx1 + fx2) * GRID_Y;
			return;
		}
		if (ix2 < ix1)
		{
			var t = ix1;
			ix1 = ix2;
			ix2 = t;
			t = fx1;
			fx1 = fx2;
			fx2 = t;
			var f = x1q;
			x1q = x2q;
			x2q = f;
			f = x1r;
			x1r = x2r;
			x2r = f;
		}
		final dx = (x2q - x1q) * edge.dy + (x2r - x1r);
		var tmp = (ix1 + 1) * 1.0 * GRID_X * edge.dy;
		tmp -= x1q * edge.dy + x1r;
		tmp *= GRID_Y;
		var yq = div(tmp, dx);
		var yr = tmp - yq * dx;
		final c1 = cell(cells, ix1);
		c1.uncovered += Std.int(sign * yq * (GRID_X + fx1));
		c1.height += Std.int(sign * yq);
		var yLast = yq;
		var c2 = cell(cells, ix1 + 1);
		if (ix1 + 1 < ix2)
		{
			final full = GRID_Y * 1.0 * GRID_X * edge.dy;
			final fullq = div(full, dx);
			final fullr = full - fullq * dx;
			var x = ix1 + 1;
			var c = c2;
			do
			{
				yq += fullq;
				yr += fullr;
				if (yr >= dx)
				{
					yq++;
					yr -= dx;
				}
				c.uncovered += Std.int(sign * (yq - yLast) * GRID_X);
				c.height += Std.int(sign * (yq - yLast));
				yLast = yq;
				x++;
				c = cell(cells, x);
			}
			while (x != ix2);
			c2 = c;
		}
		c2.uncovered += Std.int(sign * (GRID_Y - yLast) * fx2);
		c2.height += Std.int(sign * (GRID_Y - yLast));
	}

	// blit_a8: coverage to alpha along the row, for rows first...last-1
	static function blit(cells:Map<Int, TorCell>, width:Int, first:Int, last:Int, emit:(x:Int, y:Int, alpha:Int) -> Void):Void
	{
		final xs = [for (x in cells.keys()) x];
		if (xs.length == 0) return;
		xs.sort((a, b) -> a - b);
		var cover = 0;
		var k = 0;
		while (k < xs.length && xs[k] < 0)
			cover += cells.get(xs[k++]).height;
		cover *= GRID_X * 2;
		var x = 0;
		while (x < width)
		{
			var alpha:Int;
			if (k < xs.length && xs[k] == x)
			{
				final c = cells.get(xs[k++]);
				cover += c.height * GRID_X * 2;
				alpha = toAlpha(cover - c.uncovered);
			}
			else alpha = toAlpha(cover);
			if (alpha > 0)
				for (y in first...last)
					emit(x, y, alpha);
			// Past the last cell the coverage stays as it is to the edge
			if (k >= xs.length && cover == 0) break;
			x++;
		}
	}

	// GRID_AREA_TO_ALPHA for GRID_XY 2 * 256 * 15
	static inline function toAlpha(c:Int):Int return (c + (c << 4) + 256) >> 9;
}

private class TorEdge
{
	public var ytop = 0;
	public var heightLeft = 0;
	public var dir = 0;
	public var cell = 0;
	public var xq:Float = 0;
	public var xr:Float = 0;
	public var dxdyq:Float = 0;
	public var dxdyr:Float = 0;
	public var fullq:Float = 0;
	public var fullr:Float = 0;
	public var dy:Float = 0;

	public function new() {}
}

private class TorCell
{
	public var uncovered = 0;
	public var height = 0;

	public function new() {}
}
