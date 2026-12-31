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
	var linePath:Null<Array<Float>>;
	var strokes:Array<RasterItem> = [];
	var penX = 0.0;
	var penY = 0.0;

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
		linePath = [penX, penY];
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
		if (line != null) linePath = [x, y];
	}

	public function lineTo(x:Float, y:Float):Void
	{
		if (fill != null)
		{
			if (fillPath == null)
			{
				fillPath = [penX, penY];
				fillPaths.push(fillPath);
			}
			fillPath.push(x);
			fillPath.push(y);
		}
		if (line != null)
		{
			if (linePath == null) linePath = [penX, penY];
			linePath.push(x);
			linePath.push(y);
		}
		penX = x;
		penY = y;
	}

	public function curveTo(controlX:Float, controlY:Float, anchorX:Float, anchorY:Float):Void
	{
		final x0 = penX, y0 = penY;
		final length = Math.sqrt((controlX - x0) * (controlX - x0) + (controlY - y0) * (controlY - y0))
			+ Math.sqrt((anchorX - controlX) * (anchorX - controlX) + (anchorY - controlY) * (anchorY - controlY));
		final steps = Std.int(Math.max(4, Math.min(64, length / 2)));
		for (i in 1...steps + 1)
		{
			final t = i / steps, u = 1 - t;
			lineTo(u * u * x0 + 2 * u * t * controlX + t * t * anchorX, u * u * y0 + 2 * u * t * controlY + t * t * anchorY);
		}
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
		if (line != null) linePath = [penX, penY];
	}

	@:allow(openfl.display) function flush():Void
	{
		final keep = line;
		endFill();
		line = keep;
	}

	function finishLinePath():Void
	{
		if (line != null && linePath != null && linePath.length >= 4) strokes.push(Stroke(line, linePath));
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
