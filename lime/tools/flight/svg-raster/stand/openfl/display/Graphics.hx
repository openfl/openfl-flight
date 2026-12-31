package openfl.display;

import openfl.geom.Matrix;

/**
	The drawing calls the svg library makes (through format.gfx.GfxGraphics), recorded in Flash's model: a fill
	collects every subpath until endFill and closes them, filled even-odd; lines are stroked segment by segment in
	the line style current when each was drawn, over the fill of the same block. Coordinates and line thickness
	arrive in pixels. `RasterCanvas` draws what is recorded.
**/
class Graphics
{
	@:allow(openfl.display) var items:Array<RasterItem> = [];

	var fill:Null<RasterPaint>;
	var fillPaths:Array<Array<Float>> = [];
	var fillPath:Null<Array<Float>>;
	var line:Null<RasterLine>;
	// x, y and the curve's tangent at the point (NaN off curves), four values a point
	var linePath:Null<Array<Float>>;
	var strokes:Array<RasterItem> = [];
	var penX = 0.0;
	var penY = 0.0;
	// Stock OpenFL 9.5.3's logical bounds (Graphics.__inflateBounds and __strokePadding), which its Graphics cache rounds
	// and clips to (Graphics.__update): what a draw() of this Graphics into a bitmap can reach (cacheClip)
	var strokePadding = 0.0;
	var boundsSet = false;
	var boundsX = 0.0;
	var boundsY = 0.0;
	var boundsWidth = 0.0;
	var boundsHeight = 0.0;

	public function new() {}

	public function clear():Void
	{
		items = [];
		fill = null;
		fillPaths = [];
		fillPath = null;
		line = null;
		linePath = null;
		strokes = [];
		strokePadding = 0;
		boundsSet = false;
		penX = penY = 0;
	}

	public function beginFill(color:UInt = 0, alpha:Float = 1):Void
	{
		endFill();
		fill = Solid((color : Int) & 0xFFFFFF, alpha);
	}

	public function beginGradientFill(type:GradientType, colors:Array<Int>, alphas:Array<Dynamic>, ratios:Array<Dynamic>,
			matrix:Matrix = null, spreadMethod:SpreadMethod = PAD, interpolationMethod:InterpolationMethod = RGB,
			focalPointRatio:Float = 0):Void
	{
		endFill();
		final stops = [for (i in 0...colors.length) {
			color: colors[i] & 0xFFFFFF,
			alpha: i < alphas.length ? (alphas[i] : Float) : 1.0,
			ratio: i < ratios.length ? (ratios[i] : Float) / 255 : i / Math.max(1, colors.length - 1)
		}];
		final inverse = matrix == null ? new Matrix() : matrix.clone();
		inverse.invert();
		fill = Gradient(type == RADIAL, stops, inverse, spreadMethod ?? PAD, Math.max(-0.99, Math.min(0.99, focalPointRatio)));
	}

	public function lineStyle(thickness:Null<Float> = null, color:UInt = 0, alpha:Float = 1, pixelHinting:Bool = false,
			scaleMode:LineScaleMode = NORMAL, caps:CapsStyle = null, joints:JointStyle = null, miterLimit:Float = 3):Void
	{
		finishLinePath();
		// As stock's lineStyle: the padding only grows, to half the thickness (the whole of it for miter joins), rounded up
		if (thickness != null)
		{
			final padding = joints == MITER ? thickness : thickness / 2;
			if (padding > strokePadding) strokePadding = Math.ceil(padding);
		}
		if (thickness == null || Math.isNaN(thickness))
		{
			line = null;
			return;
		}
		line = {
			width: thickness <= 0 ? 1 : thickness,
			paint: Solid((color : Int) & 0xFFFFFF, alpha),
			caps: caps ?? ROUND,
			joints: joints ?? ROUND,
			miterLimit: miterLimit
		};
		linePath = [penX, penY, Math.NaN, Math.NaN];
	}

	public function moveTo(x:Float, y:Float):Void
	{
		finishLinePath();
		penX = x;
		penY = y;
		if (fill != null)
		{
			fillPath = [x, y];
			fillPaths.push(fillPath);
		}
		if (line != null) linePath = [x, y, Math.NaN, Math.NaN];
	}

	public function lineTo(x:Float, y:Float):Void
	{
		if (!Math.isFinite(x) || !Math.isFinite(y)) return;
		inflateAround(penX, penY);
		inflate(x - strokePadding, y - strokePadding);
		inflate(x + strokePadding * 2, y + strokePadding);
		pathTo(x, y);
	}

	function pathTo(x:Float, y:Float):Void
	{
		fillTo(x, y);
		strokeTo(x, y);
		penX = x;
		penY = y;
	}

	function fillTo(x:Float, y:Float):Void
	{
		if (fill == null) return;
		if (fillPath == null)
		{
			fillPath = [penX, penY];
			fillPaths.push(fillPath);
		}
		fillPath.push(x);
		fillPath.push(y);
	}

	function strokeTo(x:Float, y:Float, ?tangentX:Float, ?tangentY:Float):Void
	{
		if (line == null) return;
		if (linePath == null) linePath = [penX, penY, Math.NaN, Math.NaN];
		linePath.push(x);
		linePath.push(y);
		linePath.push(tangentX ?? Math.NaN);
		linePath.push(tangentY ?? Math.NaN);
	}

	public function curveTo(controlX:Float, controlY:Float, anchorX:Float, anchorY:Float):Void
	{
		final x0 = penX, y0 = penY;
		// Stock's curveTo bounds: the start, the curve's extreme point on each axis (or the anchor) and the anchor
		inflateAround(x0, y0);
		final ix = (controlX < anchorX && controlX > x0) || (controlX > anchorX && controlX < x0) ? anchorX
			: quadPoint((x0 - controlX) / (x0 - 2 * controlX + anchorX), x0, controlX, anchorX);
		final iy = (controlY < anchorY && controlY > y0) || (controlY > anchorY && controlY < y0) ? anchorY
			: quadPoint((y0 - controlY) / (y0 - 2 * controlY + anchorY), y0, controlY, anchorY);
		inflateAround(ix, iy);
		inflateAround(anchorX, anchorY);
		// Flattened as stock's Cairo renderer flattens it: CairoGraphics.quadraticCurveTo's cubic, decomposed by Cairo's
		// _cairo_spline_decompose at its default tolerance (0.1 device pixel) in 24.8 fixed point, the chords inside the
		// curve, so a curved edge is as thin as stock's
		final ax = fixed(x0), ay = fixed(y0), dx = fixed(anchorX), dy = fixed(anchorY);
		final bx = fixed(x0 + 2 / 3 * (controlX - x0)), by = fixed(y0 + 2 / 3 * (controlY - y0));
		final cx = fixed(anchorX + 2 / 3 * (controlX - anchorX)), cy = fixed(anchorY + 2 / 3 * (controlY - anchorY));
		final points:Array<Int> = [];
		final tangents:Array<Float> = [];
		decompose(ax, ay, bx, by, cx, cy, dx, dy, points, tangents);
		final fillPoints = points.copy();
		fillPoints.push(dx);
		fillPoints.push(dy);
		var lastX = ax, lastY = ay;
		var k = 0;
		while (k < fillPoints.length)
		{
			// _cairo_spline_add_point drops a point equal to the last one
			if (fillPoints[k] != lastX || fillPoints[k + 1] != lastY) fillTo(fillPoints[k] / 256, fillPoints[k + 1] / 256);
			lastX = fillPoints[k];
			lastY = fillPoints[k + 1];
			k += 2;
		}
		// Cairo's stroker (cairo-path-stroke-polygon.c) takes the same points with the curve's own tangent at each
		// (_cairo_spline_add_point's slope to the piece's next knot; the end takes the spline's final slope), and offsets
		// each along its normal rather than joining chords
		if (line != null)
		{
			if (linePath == null) linePath = [penX, penY, Math.NaN, Math.NaN];
			// The curve's first point takes its initial slope; where the previous segment ended a curve, the point is
			// repeated so it keeps both slopes, and the stroker joins them as Cairo joins the two faces
			final initial = slope(ax, ay, bx, by, cx, cy, dx, dy);
			final n = linePath.length;
			if (Math.isNaN(linePath[n - 2])) {
				linePath[n - 2] = initial[0];
				linePath[n - 1] = initial[1];
			} else {
				linePath.push(linePath[n - 4]);
				linePath.push(linePath[n - 3]);
				linePath.push(initial[0]);
				linePath.push(initial[1]);
			}
			var lastX = ax, lastY = ay;
			var k = 0;
			while (k < points.length)
			{
				if (points[k] != lastX || points[k + 1] != lastY) strokeTo(points[k] / 256, points[k + 1] / 256, tangents[k], tangents[k + 1]);
				lastX = points[k];
				lastY = points[k + 1];
				k += 2;
			}
			// _cairo_spline_init's final slope: from the last knot that differs from d
			final last = slope(dx, dy, cx, cy, bx, by, ax, ay);
			if (dx != lastX || dy != lastY) strokeTo(dx / 256, dy / 256, -last[0], -last[1]);
			else
			{
				linePath[linePath.length - 2] = -last[0];
				linePath[linePath.length - 1] = -last[1];
			}
		}
		penX = anchorX;
		penY = anchorY;
	}

	// _cairo_fixed_from_double: 24.8, rounded to nearest
	static inline function fixed(value:Float):Int return Math.round(value * 256);

	// _cairo_spline_decompose_into: each accepted piece adds its start point
	static function decompose(ax:Int, ay:Int, bx:Int, by:Int, cx:Int, cy:Int, dx:Int, dy:Int, points:Array<Int>, tangents:Array<Float>):Void
	{
		if (errorSquared(ax, ay, bx, by, cx, cy, dx, dy) < 0.1 * 0.1)
		{
			points.push(ax);
			points.push(ay);
			tangents.push(bx - ax);
			tangents.push(by - ay);
			return;
		}
		// _de_casteljau with _lerp_half (a + ((b - a) >> 1))
		final abx = ax + ((bx - ax) >> 1), aby = ay + ((by - ay) >> 1);
		final bcx = bx + ((cx - bx) >> 1), bcy = by + ((cy - by) >> 1);
		final cdx = cx + ((dx - cx) >> 1), cdy = cy + ((dy - cy) >> 1);
		final abbcx = abx + ((bcx - abx) >> 1), abbcy = aby + ((bcy - aby) >> 1);
		final bccdx = bcx + ((cdx - bcx) >> 1), bccdy = bcy + ((cdy - bcy) >> 1);
		final midx = abbcx + ((bccdx - abbcx) >> 1), midy = abbcy + ((bccdy - abbcy) >> 1);
		decompose(ax, ay, abx, aby, abbcx, abbcy, midx, midy, points, tangents);
		decompose(midx, midy, bccdx, bccdy, cdx, cdy, dx, dy, points, tangents);
	}

	// _cairo_spline_init's slope at a: towards the first of the other knots that differs from a
	static function slope(ax:Int, ay:Int, bx:Int, by:Int, cx:Int, cy:Int, dx:Int, dy:Int):Array<Float>
	{
		if (bx != ax || by != ay) return [bx - ax, by - ay];
		if (cx != ax || cy != ay) return [cx - ax, cy - ay];
		return [dx - ax, dy - ay];
	}

	// _cairo_spline_error_squared: the larger squared distance of b and c from the segment a-d
	static function errorSquared(ax:Int, ay:Int, bx:Int, by:Int, cx:Int, cy:Int, dx:Int, dy:Int):Float
	{
		var bdx = (bx - ax) / 256, bdy = (by - ay) / 256;
		var cdx = (cx - ax) / 256, cdy = (cy - ay) / 256;
		if (ax != dx || ay != dy)
		{
			final sx = (dx - ax) / 256, sy = (dy - ay) / 256;
			final v = sx * sx + sy * sy;
			var u = bdx * sx + bdy * sy;
			if (u >= v)
			{
				bdx -= sx;
				bdy -= sy;
			}
			else if (u > 0)
			{
				bdx -= u / v * sx;
				bdy -= u / v * sy;
			}
			u = cdx * sx + cdy * sy;
			if (u >= v)
			{
				cdx -= sx;
				cdy -= sy;
			}
			else if (u > 0)
			{
				cdx -= u / v * sx;
				cdy -= u / v * sy;
			}
		}
		final berr = bdx * bdx + bdy * bdy, cerr = cdx * cdx + cdy * cdy;
		return berr > cerr ? berr : cerr;
	}

	// Stock's __calculateBezierQuadPoint
	static function quadPoint(t:Float, start:Float, control:Float, end:Float):Float
	{
		final u = 1 - t;
		return u * u * start + 2 * u * t * control + t * t * end;
	}

	function inflateAround(x:Float, y:Float):Void
	{
		inflate(x - strokePadding, y - strokePadding);
		inflate(x + strokePadding, y + strokePadding);
	}

	// Stock's __inflateBounds
	function inflate(x:Float, y:Float):Void
	{
		if (!boundsSet)
		{
			boundsSet = true;
			boundsX = x;
			boundsY = y;
			boundsWidth = boundsHeight = 0;
			return;
		}
		if (x < boundsX)
		{
			boundsWidth += boundsX - x;
			boundsX = x;
		}
		if (y < boundsY)
		{
			boundsHeight += boundsY - y;
			boundsY = y;
		}
		if (x > boundsX + boundsWidth) boundsWidth = x - boundsX;
		if (y > boundsY + boundsHeight) boundsHeight = y - boundsY;
	}

	/**
		The device pixels a draw() of this Graphics (untransformed, pixel ratio 1) reaches in stock OpenFL, whose Graphics
		cache (Graphics.__update) starts at the bounds' origin rounded to a whole pixel and is ceil(size + 1) pixels wide
		and high: an edge whose origin rounds up loses what lies above or left of it. Null when stock draws nothing.
		Lime's tools' SVG icons are stock's output, so this is matched here only; runtime drawing follows Flash.
	**/
	@:allow(openfl.display) function cacheClip():Null<{x:Int, y:Int, width:Int, height:Int}>
	{
		if (!boundsSet || boundsWidth <= 0 || boundsHeight <= 0 || boundsWidth < 1 || boundsHeight < 1) return null;
		return {
			x: Std.int(Math.fround(boundsX)),
			y: Std.int(Math.fround(boundsY)),
			width: Math.ceil(boundsWidth + 1),
			height: Math.ceil(boundsHeight + 1)
		};
	}

	public function endFill():Void
	{
		finishLinePath();
		if (fill != null && fillPaths.length > 0) items.push(Fill(fill, fillPaths));
		for (stroke in strokes)
			items.push(stroke);
		strokes = [];
		fill = null;
		fillPaths = [];
		fillPath = null;
		if (line != null) linePath = [penX, penY, Math.NaN, Math.NaN];
	}

	@:allow(openfl.display) function flush():Void
	{
		final keep = line;
		endFill();
		line = keep;
	}

	function finishLinePath():Void
	{
		if (line != null && linePath != null && linePath.length >= 8) strokes.push(Stroke(line, linePath));
		linePath = null;
	}
}

typedef RasterStop =
{
	color:Int,
	alpha:Float,
	ratio:Float
}

typedef RasterLine =
{
	width:Float,
	paint:RasterPaint,
	caps:CapsStyle,
	joints:JointStyle,
	miterLimit:Float
}

enum RasterPaint
{
	Solid(color:Int, alpha:Float);
	Gradient(radial:Bool, stops:Array<RasterStop>, inverse:Matrix, spread:SpreadMethod, focal:Float);
}

enum RasterItem
{
	Fill(paint:RasterPaint, paths:Array<Array<Float>>);
	Stroke(line:RasterLine, path:Array<Float>);
}
