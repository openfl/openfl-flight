package lime.graphics.cairo;

#if (hl || cpp)
import lime._internal.flight.CairoImageContext;
import lime.math.Matrix3;
import lime.math.Rectangle;
import lime.math.Vector2;

class Cairo
{
	public static var version(get, null):Int;
	public static var versionString(get, null):String;

	public var antialias(get, set):CairoAntialias;
	public var currentPoint(get, never):Vector2;
	public var dash(get, set):Array<Float>;
	public var dashCount(get, never):Int;
	public var fillRule(get, set):CairoFillRule;
	public var fontFace(get, set):CairoFontFace;
	public var fontOptions(get, set):CairoFontOptions;
	public var groupTarget(get, never):CairoSurface;
	public var hasCurrentPoint(get, never):Bool;
	public var lineCap(get, set):CairoLineCap;
	public var lineJoin(get, set):CairoLineJoin;
	public var lineWidth(get, set):Float;
	public var matrix(get, set):Matrix3;
	public var miterLimit(get, set):Float;
	public var source(get, set):CairoPattern;
	public var target(get, null):CairoSurface;
	public var tolerance(get, set):Float;
	public var userData:Dynamic;
	private var context:CairoImageContext;
	private var surface:CairoSurface;

	public function new(surface:CairoSurface = null):Void
	{
		this.surface = surface;
		context = surface == null ? null : (cast surface:CairoSurface.ImageSurfaceStorage).context.forDrawing();
	}

	@:allow(lime.graphics.RenderContext)
	private static function bindWindowSurface(cairo:Cairo, context:CairoImageContext):Cairo
	{
		if (context == null) return null;
		if (cairo == null) cairo = new Cairo();
		if (cairo.context != context)
		{
			cairo.context = context;
			cairo.surface = new CairoSurface({context: context, data: null, format: cast context.surfaceFormat(), stride: context.surfaceStride()});
		}
		return cairo;
	}

	public function arc(xc:Float, yc:Float, radius:Float, angle1:Float, angle2:Float):Void context.arc(xc, yc, radius, angle1, angle2);
	public function arcNegative(xc:Float, yc:Float, radius:Float, angle1:Float, angle2:Float):Void
		context.arcNegative(xc, yc, radius, angle1, angle2);
	public function clip():Void context.clip();
	public function clipExtents(x1:Float, y1:Float, x2:Float, y2:Float):Void context.clipExtents(x1, y1, x2, y2);
	public function clipPreserve():Void context.clipPreserve();
	public function closePath():Void context.closePath();
	public function copyPage():Void context.copyPage();
	public function curveTo(x1:Float, y1:Float, x2:Float, y2:Float, x3:Float, y3:Float):Void context.curveTo(x1, y1, x2, y2, x3, y3);
	public function fill():Void context.fill();
	public function fillExtents(x1:Float, y1:Float, x2:Float, y2:Float):Void context.fillExtents(x1, y1, x2, y2);
	public function fillPreserve():Void context.fillPreserve();
	#if (lime >= "8.4.0-rc.1")
	/**
		The extents of the current clip region, in user space: the smallest rectangle that
		contains it, as `cairo_clip_extents()` gives it.
		@return A `Rectangle` from the extents' top left corner (`x1`, `y1`) to their bottom right corner
		(`x2`, `y2`), or `null` where Cairo isn't available.
	**/
	public function getClipExtents():Rectangle return extentsRectangle(0);

	/**
		The extents of the area that `fill()` would cover with the current path and fill rule,
		in user space, as `cairo_fill_extents()` gives it, ignoring the clip. An empty path
		gives an empty rectangle at 0, 0.
		@return A `Rectangle` from the extents' top left corner (`x1`, `y1`) to their bottom right corner
		(`x2`, `y2`), or `null` where Cairo isn't available.
	**/
	public function getFillExtents():Rectangle return extentsRectangle(1);
	#end
	public function getOperator():CairoOperator return context.getOperator();
	public function identityMatrix():Void context.identityMatrix();
	public function inClip(x:Float, y:Float):Bool return context.inClip(x, y);
	public function inFill(x:Float, y:Float):Bool return context.inFill(x, y);
	public function inStroke(x:Float, y:Float):Bool return context.inStroke(x, y);
	public function lineTo(x:Float, y:Float):Void context.lineTo(x, y);
	public function mask(pattern:CairoPattern):Void context.mask(cast pattern);
	public function maskSurface(surface:CairoSurface, x:Float, y:Float):Void
		context.maskSurface((cast surface:CairoSurface.ImageSurfaceStorage).context, x, y);
	public function moveTo(x:Float, y:Float):Void context.moveTo(x, y);
	public function newPath():Void context.newPath();
	public function paint():Void context.paint();
	public function paintWithAlpha(alpha:Float):Void context.paintWithAlpha(alpha);
	public function popGroup():CairoPattern return cast context.popGroup();
	public function popGroupToSource():Void context.popGroupToSource();
	public function pushGroup():Void context.pushGroup();
	public function pushGroupWithContent(content:CairoContent):Void context.pushGroup(content);
	public function rectangle(x:Float, y:Float, width:Float, height:Float):Void context.rectangle(x, y, width, height);
	public function relCurveTo(dx1:Float, dy1:Float, dx2:Float, dy2:Float, dx3:Float, dy3:Float):Void
		context.relCurveTo(dx1, dy1, dx2, dy2, dx3, dy3);
	public function relLineTo(dx:Float, dy:Float):Void context.relLineTo(dx, dy);
	public function relMoveTo(dx:Float, dy:Float):Void context.relMoveTo(dx, dy);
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
	public function showPage():Void context.showPage();
	public function showText(utf8:String):Void context.showText(utf8);
	public function status():CairoStatus return context.status();
	public function stroke():Void context.stroke();
	#if (lime >= "8.4.0-rc.1")
	/**
		The extents of the area that `stroke()` would cover with the current path and line
		settings, in user space, as `cairo_stroke_extents()` gives it, ignoring the clip. An
		empty path gives an empty rectangle at 0, 0.
		@return A `Rectangle` from the extents' top left corner (`x1`, `y1`) to their bottom right corner
		(`x2`, `y2`), or `null` where Cairo isn't available.
	**/
	public function getStrokeExtents():Rectangle return extentsRectangle(2);

	private function extentsRectangle(kind:Int):Rectangle
	{
		final extents = context.extents(kind);
		return new Rectangle(extents[0], extents[1], extents[2] - extents[0], extents[3] - extents[1]);
	}
	#end
	public function strokeExtents(x1:Float, y1:Float, x2:Float, y2:Float):Void context.strokeExtents(x1, y1, x2, y2);
	public function strokePreserve():Void context.strokePreserve();
	public function textPath(utf8:String):Void context.textPath(utf8);
	public function transform(matrix:Matrix3):Void context.transform(matrix.a, matrix.b, matrix.c, matrix.d, matrix.tx, matrix.ty);
	public function translate(x:Float, y:Float):Void context.translate(x, y);

	private static function get_version():Int return CairoImageContext.version();
	private static function get_versionString():String return CairoImageContext.versionString();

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
	private function get_dash():Array<Float> return context.getDash();
	private function set_dash(value:Array<Float>):Array<Float>
	{
		context.setDash(value);
		return value;
	}
	private function get_dashCount():Int return context.getDashCount();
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
	private function get_fontOptions():CairoFontOptions return cast context.getFontOptions();
	private function set_fontOptions(value:CairoFontOptions):CairoFontOptions
	{
		context.setFontOptions(cast value);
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
	private function get_miterLimit():Float return context.getMiterLimit();
	private function set_miterLimit(value:Float):Float
	{
		context.setMiterLimit(value);
		return value;
	}
	private function get_tolerance():Float return context.getTolerance();
	private function set_tolerance(value:Float):Float
	{
		context.setTolerance(value);
		return value;
	}
	private function get_target():CairoSurface return surface;
	private function get_groupTarget():CairoSurface
	{
		if (!context.hasGroup()) return surface;
		final target = context.forGroupTarget();
		return new CairoSurface({context: target, data: null, format: target.surfaceFormat(), stride: target.surfaceStride()});
	}
	private function get_source():CairoPattern return cast context.getSource();
	private function set_source(value:CairoPattern):CairoPattern
	{
		context.setSource(cast value);
		return value;
	}
}
#elseif ((js && html5) || eval || neko)
// Lime 8.3.2 exposes these results when the native Cairo backend is disabled.
import lime.math.Matrix3;
import lime.math.Vector2;

#if !lime_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(lime._internal.backend.native.NativeCFFI)
class Cairo
{
	public static var version(get, null):Int;
	public static var versionString(get, null):String;

	public var antialias(get, set):CairoAntialias;
	public var currentPoint(get, never):Vector2;
	public var dash(get, set):Array<Float>;
	public var dashCount(get, never):Int;
	public var fillRule(get, set):CairoFillRule;
	public var fontFace(get, set):CairoFontFace;
	public var fontOptions(get, set):CairoFontOptions;
	public var groupTarget(get, never):CairoSurface;
	public var hasCurrentPoint(get, never):Bool;
	public var lineCap(get, set):CairoLineCap;
	public var lineJoin(get, set):CairoLineJoin;
	public var lineWidth(get, set):Float;
	public var matrix(get, set):Matrix3;
	public var miterLimit(get, set):Float;
	#if (haxe_ver < "4.0.0")
	public var operator(get, set):CairoOperator;
	#end
	public var source(get, set):CairoPattern;
	public var target(get, null):CairoSurface;
	public var tolerance(get, set):Float;
	public var userData:Dynamic;

	public function new(surface:CairoSurface = null):Void {}

	public function arc(xc:Float, yc:Float, radius:Float, angle1:Float, angle2:Float):Void {}

	public function arcNegative(xc:Float, yc:Float, radius:Float, angle1:Float, angle2:Float):Void {}

	public function clip():Void {}

	public function clipExtents(x1:Float, y1:Float, x2:Float, y2:Float):Void {}

	public function clipPreserve():Void {}

	public function closePath():Void {}

	public function copyPage():Void {}

	public function curveTo(x1:Float, y1:Float, x2:Float, y2:Float, x3:Float, y3:Float):Void {}

	public function fill():Void {}

	public function fillExtents(x1:Float, y1:Float, x2:Float, y2:Float):Void {}

	public function fillPreserve():Void {}

	#if (lime >= "8.4.0-rc.1")
	public function getClipExtents():lime.math.Rectangle return null;

	public function getFillExtents():lime.math.Rectangle return null;

	public function getStrokeExtents():lime.math.Rectangle return null;
	#end

	public function getOperator():CairoOperator return cast 0;

	public function identityMatrix():Void {}

	public function inClip(x:Float, y:Float):Bool return false;

	public function inFill(x:Float, y:Float):Bool return false;

	public function inStroke(x:Float, y:Float):Bool return false;

	public function lineTo(x:Float, y:Float):Void {}

	public function mask(pattern:CairoPattern):Void {}

	public function maskSurface(surface:CairoSurface, x:Float, y:Float):Void {}

	public function moveTo(x:Float, y:Float):Void {}

	public function newPath():Void {}

	public function paint():Void {}

	public function paintWithAlpha(alpha:Float):Void {}

	public function popGroup():CairoPattern return null;

	public function popGroupToSource():Void {}

	public function pushGroup():Void {}

	public function pushGroupWithContent(content:CairoContent):Void {}

	@:noCompletion private function recreate(surface:CairoSurface):Void {}

	public function rectangle(x:Float, y:Float, width:Float, height:Float):Void {}

	public function relCurveTo(dx1:Float, dy1:Float, dx2:Float, dy2:Float, dx3:Float, dy3:Float):Void {}

	public function relLineTo(dx:Float, dy:Float):Void {}

	public function relMoveTo(dx:Float, dy:Float):Void {}

	public function resetClip():Void {}

	public function restore():Void {}

	public function rotate(amount:Float):Void {}

	public function save():Void {}

	public function scale(x:Float, y:Float):Void {}

	public function setFontSize(size:Float):Void {}

	public function setOperator(value:CairoOperator):CairoOperator return value;

	public function setSourceRGB(r:Float, g:Float, b:Float):Void {}

	public function setSourceRGBA(r:Float, g:Float, b:Float, a:Float):Void {}

	public function setSourceSurface(surface:CairoSurface, x:Float, y:Float):Void {}

	public function showGlyphs(glyphs:Array<CairoGlyph>):Void {}

	public function showPage():Void {}

	public function showText(utf8:String):Void {}

	public function status():CairoStatus return cast 0;

	public function stroke():Void {}

	public function strokeExtents(x1:Float, y1:Float, x2:Float, y2:Float):Void {}

	public function strokePreserve():Void {}

	public function textPath(utf8:String):Void {}

	public function transform(matrix:Matrix3):Void {}

	public function translate(x:Float, y:Float):Void {}

	// Get & Set Methods
	@:noCompletion private function get_antialias():CairoAntialias return cast 0;

	@:noCompletion private function set_antialias(value:CairoAntialias):CairoAntialias return value;

	@:noCompletion private function get_currentPoint():Vector2 return null;

	@:noCompletion private function get_dash():Array<Float> return [];

	@:noCompletion private function set_dash(value:Array<Float>):Array<Float> return value;

	@:noCompletion private function get_dashCount():Int return 0;

	@:noCompletion private function get_fillRule():CairoFillRule return cast 0;

	@:noCompletion private function set_fillRule(value:CairoFillRule):CairoFillRule return value;

	@:noCompletion private function get_fontFace():CairoFontFace return cast 0;

	@:noCompletion private function set_fontFace(value:CairoFontFace):CairoFontFace return value;

	@:noCompletion private function get_fontOptions():CairoFontOptions return null;

	@:noCompletion private function set_fontOptions(value:CairoFontOptions):CairoFontOptions return value;

	@:noCompletion private function get_groupTarget():CairoSurface return cast 0;

	@:noCompletion private function get_hasCurrentPoint():Bool return false;

	@:noCompletion private function get_lineCap():CairoLineCap return 0;

	@:noCompletion private function set_lineCap(value:CairoLineCap):CairoLineCap return value;

	@:noCompletion private function get_lineJoin():CairoLineJoin return 0;

	@:noCompletion private function set_lineJoin(value:CairoLineJoin):CairoLineJoin return value;

	@:noCompletion private function get_lineWidth():Float return 0;

	@:noCompletion private function set_lineWidth(value:Float):Float return value;

	@:noCompletion private function get_matrix():Matrix3 return null;

	@:noCompletion private function set_matrix(value:Matrix3):Matrix3 return value;

	@:noCompletion private function get_miterLimit():Float return 0;

	@:noCompletion private function set_miterLimit(value:Float):Float return value;

	#if (haxe_ver < "4.0.0")
	@:noCompletion private function get_operator():CairoOperator return cast 0;

	@:noCompletion private function set_operator(value:CairoOperator):CairoOperator return value;
	#end

	@:noCompletion private function get_source():CairoPattern return cast 0;

	@:noCompletion private function set_source(value:CairoPattern):CairoPattern return value;

	@:noCompletion private function get_target():CairoSurface return cast 0;

	@:noCompletion private function get_tolerance():Float return 0;

	@:noCompletion private function set_tolerance(value:Float):Float return value;

	private static function get_version():Int return 0;

	private static function get_versionString():String return "";
}
#end
