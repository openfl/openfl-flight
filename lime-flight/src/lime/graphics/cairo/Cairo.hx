package lime.graphics.cairo;

#if (hl || cpp)
import flighthost.CairoImageContext;
import lime.math.Matrix3;
import lime.math.Vector2;

class Cairo
{
	public var antialias(get, set):CairoAntialias;
	public var currentPoint(get, never):Vector2;
	public var fillRule(get, set):CairoFillRule;
	public var fontFace(get, set):CairoFontFace;
	public var groupTarget(get, never):CairoSurface;
	public var hasCurrentPoint(get, never):Bool;
	public var lineCap(get, set):CairoLineCap;
	public var lineJoin(get, set):CairoLineJoin;
	public var lineWidth(get, set):Float;
	public var matrix(get, set):Matrix3;
	public var source(get, set):CairoPattern;
	public var target(get, null):CairoSurface;
	public var userData:Dynamic;
	private final context:CairoImageContext;
	private final surface:CairoSurface;

	public function new(surface:CairoSurface = null):Void
	{
		this.surface = surface;
		context = surface == null ? null : (cast surface:CairoSurface.ImageSurfaceStorage).context.forDrawing();
	}

	public function arc(xc:Float, yc:Float, radius:Float, angle1:Float, angle2:Float):Void context.arc(xc, yc, radius, angle1, angle2);
	public function clip():Void context.clip();
	public function closePath():Void context.closePath();
	public function curveTo(x1:Float, y1:Float, x2:Float, y2:Float, x3:Float, y3:Float):Void context.curveTo(x1, y1, x2, y2, x3, y3);
	public function fill():Void context.fill();
	public function fillPreserve():Void context.fillPreserve();
	public function getOperator():CairoOperator return context.getOperator();
	public function identityMatrix():Void context.identityMatrix();
	public function lineTo(x:Float, y:Float):Void context.lineTo(x, y);
	public function mask(pattern:CairoPattern):Void context.mask(pattern);
	public function maskSurface(surface:CairoSurface, x:Float, y:Float):Void
		context.maskSurface((cast surface:CairoSurface.ImageSurfaceStorage).context, x, y);
	public function moveTo(x:Float, y:Float):Void context.moveTo(x, y);
	public function newPath():Void context.newPath();
	public function paint():Void context.paint();
	public function paintWithAlpha(alpha:Float):Void context.paintWithAlpha(alpha);
	public function popGroup():CairoPattern return context.popGroup();
	public function popGroupToSource():Void context.popGroupToSource();
	public function pushGroup():Void context.pushGroup();
	public function pushGroupWithContent(content:CairoContent):Void context.pushGroup(content);
	public function rectangle(x:Float, y:Float, width:Float, height:Float):Void context.rectangle(x, y, width, height);
	public function resetClip():Void context.resetClip();
	public function restore():Void context.restore();
	public function rotate(amount:Float):Void context.rotate(amount);
	public function save():Void context.save();
	public function scale(x:Float, y:Float):Void context.scale(x, y);
	public function setFontSize(size:Float):Void context.setFontSize(size);
	public function setOperator(value:CairoOperator):CairoOperator return context.setOperator(value);
	public function setSourceRGB(r:Float, g:Float, b:Float):Void context.setSourceRGB(r, g, b);
	public function setSourceRGBA(r:Float, g:Float, b:Float, a:Float):Void context.setSourceRGBA(r, g, b, a);
	public function setSourceSurface(surface:CairoSurface, x:Float, y:Float):Void
		context.setSourceSurface((cast surface:CairoSurface.ImageSurfaceStorage).context, x, y);
	public function showGlyphs(glyphs:Array<CairoGlyph>):Void context.showGlyphs(glyphs);
	public function showText(utf8:String):Void context.showText(utf8);
	public function status():CairoStatus return context.status();
	public function stroke():Void context.stroke();
	public function strokePreserve():Void context.strokePreserve();
	public function textPath(utf8:String):Void context.textPath(utf8);
	public function transform(matrix:Matrix3):Void context.transform(matrix.a, matrix.b, matrix.c, matrix.d, matrix.tx, matrix.ty);
	public function translate(x:Float, y:Float):Void context.translate(x, y);

	private function get_antialias():CairoAntialias return context.getAntialias();
	private function set_antialias(value:CairoAntialias):CairoAntialias
	{
		context.setAntialias(value);
		return value;
	}
	private function get_currentPoint():Vector2
	{
		final point = context.currentPoint();
		return new Vector2(point.x, point.y);
	}
	private function get_hasCurrentPoint():Bool return context.hasCurrentPoint();
	private function get_fillRule():CairoFillRule return context.getFillRule();
	private function set_fillRule(value:CairoFillRule):CairoFillRule
	{
		context.setFillRule(value);
		return value;
	}
	private function get_fontFace():CairoFontFace return cast context.getFontFace();
	private function set_fontFace(value:CairoFontFace):CairoFontFace
	{
		context.setFontFace(cast value);
		return value;
	}
	private function get_lineCap():CairoLineCap return context.getLineCap();
	private function set_lineCap(value:CairoLineCap):CairoLineCap
	{
		context.setLineCap(value);
		return value;
	}
	private function get_lineJoin():CairoLineJoin return context.getLineJoin();
	private function set_lineJoin(value:CairoLineJoin):CairoLineJoin
	{
		context.setLineJoin(value);
		return value;
	}
	private function get_lineWidth():Float return context.lineWidth;
	private function set_lineWidth(value:Float):Float return context.lineWidth = value;
	private function get_matrix():Matrix3
	{
		final values = context.getMatrix();
		return new Matrix3(values[0], values[1], values[2], values[3], values[4], values[5]);
	}
	private function set_matrix(value:Matrix3):Matrix3
	{
		context.setMatrix(value.a, value.b, value.c, value.d, value.tx, value.ty);
		return value;
	}
	private function get_target():CairoSurface return surface;
	private function get_groupTarget():CairoSurface
	{
		if (!context.hasGroup()) return surface;
		final target = context.forGroupTarget();
		return new CairoSurface({context: target, data: null, format: target.surfaceFormat(), stride: target.surfaceStride()});
	}
	private function get_source():CairoPattern return context.getSource();
	private function set_source(value:CairoPattern):CairoPattern
	{
		context.setSource(value);
		return value;
	}
}
#end
