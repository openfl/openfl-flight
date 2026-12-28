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
			// The surface's data is its pixel memory where the window's image has one, as Lime's window surface gives
			final backing:haxe.io.Bytes = @:privateAccess context.backing;
			cairo.surface = new CairoSurface({context: context, data: backing == null ? null : (backing : lime.utils.DataPointer),
				format: cast context.surfaceFormat(), stride: context.surfaceStride()});
		}
		return cairo;
	}

	public function arc(xc:Float, yc:Float, radius:Float, angle1:Float, angle2:Float):Void context.arc(xc, yc, radius, angle1, angle2);
	public function arcNegative(xc:Float, yc:Float, radius:Float, angle1:Float, angle2:Float):Void
		context.arcNegative(xc, yc, radius, angle1, angle2);
	public function clip():Void context.clip();
	@:deprecated("clipExtents() can't give its results, as Haxe passes numbers by value. Use getClipExtents()")
	public function clipExtents(x1:Float, y1:Float, x2:Float, y2:Float):Void context.clipExtents(x1, y1, x2, y2);
	public function clipPreserve():Void context.clipPreserve();
	public function closePath():Void context.closePath();
	public function copyPage():Void context.copyPage();
	public function curveTo(x1:Float, y1:Float, x2:Float, y2:Float, x3:Float, y3:Float):Void context.curveTo(x1, y1, x2, y2, x3, y3);
	public function fill():Void context.fill();
	@:deprecated("fillExtents() can't give its results, as Haxe passes numbers by value. Use getFillExtents()")
	public function fillExtents(x1:Float, y1:Float, x2:Float, y2:Float):Void context.fillExtents(x1, y1, x2, y2);
	public function fillPreserve():Void context.fillPreserve();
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
	@:deprecated("strokeExtents() can't give its results, as Haxe passes numbers by value. Use getStrokeExtents()")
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
#else
// Off the native targets, Lime 8.4.0's own class, whose calls need its native Cairo backend
import lime._internal.backend.native.NativeCFFI;
import lime.math.Matrix3;
import lime.math.Rectangle;
import lime.math.Vector2;
import lime.system.CFFI;
import lime.system.CFFIPointer;
import lime.text.Glyph;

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

	@:noCompletion private var handle:CFFIPointer;

	public function new(surface:CairoSurface = null):Void
	{
		if (surface != null)
		{
			#if (lime_cffi && lime_cairo && !macro)
			handle = NativeCFFI.lime_cairo_create(surface);
			#end
		}
	}

	public function arc(xc:Float, yc:Float, radius:Float, angle1:Float, angle2:Float):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_arc(handle, xc, yc, radius, angle1, angle2);
		#end
	}

	public function arcNegative(xc:Float, yc:Float, radius:Float, angle1:Float, angle2:Float):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_arc_negative(handle, xc, yc, radius, angle1, angle2);
		#end
	}

	public function clip():Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_clip(handle);
		#end
	}

	@:deprecated("clipExtents() can't give its results, as Haxe passes numbers by value. Use getClipExtents()")
	public function clipExtents(x1:Float, y1:Float, x2:Float, y2:Float):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_clip_extents(handle, x1, y1, x2, y2);
		#end
	}

	public function clipPreserve():Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_clip_preserve(handle);
		#end
	}

	public function closePath():Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_close_path(handle);
		#end
	}

	public function copyPage():Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_copy_page(handle);
		#end
	}

	public function curveTo(x1:Float, y1:Float, x2:Float, y2:Float, x3:Float, y3:Float):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_curve_to(handle, x1, y1, x2, y2, x3, y3);
		#end
	}

	public function fill():Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_fill(handle);
		#end
	}

	@:deprecated("fillExtents() can't give its results, as Haxe passes numbers by value. Use getFillExtents()")
	public function fillExtents(x1:Float, y1:Float, x2:Float, y2:Float):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_fill_extents(handle, x1, y1, x2, y2);
		#end
	}

	public function fillPreserve():Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_fill_preserve(handle);
		#end
	}

	/**
		The extents of the current clip region, in user space: the smallest rectangle that
		contains it, as `cairo_clip_extents()` gives it.
		@return A `Rectangle` from the extents' top left corner (`x1`, `y1`) to their bottom right corner
		(`x2`, `y2`), or `null` where Cairo isn't available.
	**/
	public function getClipExtents():Rectangle
	{
		#if (lime_cffi && lime_cairo && !macro)
		#if hl
		return NativeCFFI.lime_cairo_get_clip_extents(handle, new Rectangle());
		#else
		var rect:Dynamic = NativeCFFI.lime_cairo_get_clip_extents(handle);
		return new Rectangle(rect.x, rect.y, rect.width, rect.height);
		#end
		#else
		return null;
		#end
	}

	/**
		The extents of the area that `fill()` would cover with the current path and fill rule,
		in user space, as `cairo_fill_extents()` gives it, ignoring the clip. An empty path
		gives an empty rectangle at 0, 0.
		@return A `Rectangle` from the extents' top left corner (`x1`, `y1`) to their bottom right corner
		(`x2`, `y2`), or `null` where Cairo isn't available.
	**/
	public function getFillExtents():Rectangle
	{
		#if (lime_cffi && lime_cairo && !macro)
		#if hl
		return NativeCFFI.lime_cairo_get_fill_extents(handle, new Rectangle());
		#else
		var rect:Dynamic = NativeCFFI.lime_cairo_get_fill_extents(handle);
		return new Rectangle(rect.x, rect.y, rect.width, rect.height);
		#end
		#else
		return null;
		#end
	}

	public function getOperator():CairoOperator
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_get_operator(handle);
		#end

		return cast 0;
	}

	/**
		The extents of the area that `stroke()` would cover with the current path and line
		settings, in user space, as `cairo_stroke_extents()` gives it, ignoring the clip. An
		empty path gives an empty rectangle at 0, 0.
		@return A `Rectangle` from the extents' top left corner (`x1`, `y1`) to their bottom right corner
		(`x2`, `y2`), or `null` where Cairo isn't available.
	**/
	public function getStrokeExtents():Rectangle
	{
		#if (lime_cffi && lime_cairo && !macro)
		#if hl
		return NativeCFFI.lime_cairo_get_stroke_extents(handle, new Rectangle());
		#else
		var rect:Dynamic = NativeCFFI.lime_cairo_get_stroke_extents(handle);
		return new Rectangle(rect.x, rect.y, rect.width, rect.height);
		#end
		#else
		return null;
		#end
	}

	public function identityMatrix():Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_identity_matrix(handle);
		#end
	}

	public function inClip(x:Float, y:Float):Bool
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_in_clip(handle, x, y);
		#else
		return false;
		#end
	}

	public function inFill(x:Float, y:Float):Bool
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_in_fill(handle, x, y);
		#else
		return false;
		#end
	}

	public function inStroke(x:Float, y:Float):Bool
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_in_stroke(handle, x, y);
		#else
		return false;
		#end
	}

	public function lineTo(x:Float, y:Float):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_line_to(handle, x, y);
		#end
	}

	public function mask(pattern:CairoPattern):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_mask(handle, pattern);
		#end
	}

	public function maskSurface(surface:CairoSurface, x:Float, y:Float):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_mask_surface(handle, surface, x, y);
		#end
	}

	public function moveTo(x:Float, y:Float):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_move_to(handle, x, y);
		#end
	}

	public function newPath():Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_new_path(handle);
		#end
	}

	public function paint():Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_paint(handle);
		#end
	}

	public function paintWithAlpha(alpha:Float):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_paint_with_alpha(handle, alpha);
		#end
	}

	public function popGroup():CairoPattern
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_pop_group(handle);
		#else
		return null;
		#end
	}

	public function popGroupToSource():Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_pop_group_to_source(handle);
		#end
	}

	public function pushGroup():Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_push_group(handle);
		#end
	}

	public function pushGroupWithContent(content:CairoContent):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_push_group_with_content(handle, content);
		#end
	}

	@:noCompletion private function recreate(surface:CairoSurface):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		handle = NativeCFFI.lime_cairo_create(surface);
		#end
	}

	public function rectangle(x:Float, y:Float, width:Float, height:Float):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_rectangle(handle, x, y, width, height);
		#end
	}

	public function relCurveTo(dx1:Float, dy1:Float, dx2:Float, dy2:Float, dx3:Float, dy3:Float):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_rel_curve_to(handle, dx1, dy1, dx2, dy2, dx3, dy3);
		#end
	}

	public function relLineTo(dx:Float, dy:Float):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_rel_line_to(handle, dx, dy);
		#end
	}

	public function relMoveTo(dx:Float, dy:Float):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_rel_move_to(handle, dx, dy);
		#end
	}

	public function resetClip():Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_reset_clip(handle);
		#end
	}

	public function restore():Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_restore(handle);
		#end
	}

	public function rotate(amount:Float):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_rotate(handle, amount);
		#end
	}

	public function save():Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_save(handle);
		#end
	}

	public function scale(x:Float, y:Float):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_scale(handle, x, y);
		#end
	}

	public function setFontSize(size:Float):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_set_font_size(handle, size);
		#end
	}

	public function setOperator(value:CairoOperator):CairoOperator
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_set_operator(handle, value);
		#end

		return value;
	}

	public function setSourceRGB(r:Float, g:Float, b:Float):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_set_source_rgb(handle, r, g, b);
		#end
	}

	public function setSourceRGBA(r:Float, g:Float, b:Float, a:Float):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_set_source_rgba(handle, r, g, b, a);
		#end
	}

	public function setSourceSurface(surface:CairoSurface, x:Float, y:Float):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_set_source_surface(handle, surface, x, y);
		#end
	}

	public function showGlyphs(glyphs:Array<CairoGlyph>):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		// Packed as three doubles a glyph, the index, x and y, so that native code
		// reads them in a plain loop instead of looking up each glyph's fields
		var length = glyphs.length;
		if (length == 0) return;

		var data = haxe.io.Bytes.alloc(length * 24);
		var glyph:CairoGlyph;

		for (i in 0...length)
		{
			glyph = glyphs[i];
			data.setDouble(i * 24, glyph.index);
			data.setDouble(i * 24 + 8, glyph.x);
			data.setDouble(i * 24 + 16, glyph.y);
		}

		NativeCFFI.lime_cairo_show_glyph_data(handle, data, length);
		#end
	}

	public function showPage():Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_show_page(handle);
		#end
	}

	public function showText(utf8:String):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_show_text(handle, utf8);
		#end
	}

	public function status():CairoStatus
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_status(handle);
		#else
		return cast 0;
		#end
	}

	public function stroke():Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_stroke(handle);
		#end
	}

	@:deprecated("strokeExtents() can't give its results, as Haxe passes numbers by value. Use getStrokeExtents()")
	public function strokeExtents(x1:Float, y1:Float, x2:Float, y2:Float):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_stroke_extents(handle, x1, y1, x2, y2);
		#end
	}

	public function strokePreserve():Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_stroke_preserve(handle);
		#end
	}

	public function textPath(utf8:String):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_text_path(handle, utf8);
		#end
	}

	public function transform(matrix:Matrix3):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		#if hl
		NativeCFFI.lime_cairo_transform(handle, matrix.toCairoMatrix3());
		#else
		NativeCFFI.lime_cairo_transform(handle, matrix.a, matrix.b, matrix.c, matrix.d, matrix.tx, matrix.ty);
		#end
		#end
	}

	public function translate(x:Float, y:Float):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_translate(handle, x, y);
		#end
	}

	// Get & Set Methods
	@:noCompletion private function get_antialias():CairoAntialias
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_get_antialias(handle);
		#end

		return cast 0;
	}

	@:noCompletion private function set_antialias(value:CairoAntialias):CairoAntialias
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_set_antialias(handle, value);
		#end

		return value;
	}

	@:noCompletion private function get_currentPoint():Vector2
	{
		#if (lime_cffi && lime_cairo && !macro)
		#if hl
		return NativeCFFI.lime_cairo_get_current_point(handle, new Vector2());
		#else
		// Written into bytes of its own, rather than an object of boxed Floats
		var values = haxe.io.Bytes.alloc(16);
		NativeCFFI.lime_cairo_get_current_point(handle, values);
		return new Vector2(values.getDouble(0), values.getDouble(8));
		#end
		#end

		return null;
	}

	@:noCompletion private function get_dash():Array<Float>
	{
		#if (lime_cffi && lime_cairo && !macro)
		#if hl
		var result:hl.NativeArray<Float> = NativeCFFI.lime_cairo_get_dash(handle);
		if (result == null) return [];
		var _result = [];
		for (i in 0...result.length)
			_result[i] = result[i];
		return _result;
		#else
		var result:Dynamic = NativeCFFI.lime_cairo_get_dash(handle);
		return result;
		#end
		#end

		return [];
	}

	@:noCompletion private function set_dash(value:Array<Float>):Array<Float>
	{
		#if (lime_cffi && lime_cairo && !macro)
		#if hl
		var _value = new hl.NativeArray<Float>(value.length);
		for (i in 0...value.length)
			_value[i] = value[i];
		NativeCFFI.lime_cairo_set_dash(handle, _value);
		#else
		NativeCFFI.lime_cairo_set_dash(handle, value);
		#end
		#end

		return value;
	}

	@:noCompletion private function get_dashCount():Int
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_get_dash_count(handle);
		#end

		return 0;
	}

	@:noCompletion private function get_fillRule():CairoFillRule
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_get_fill_rule(handle);
		#end

		return cast 0;
	}

	@:noCompletion private function set_fillRule(value:CairoFillRule):CairoFillRule
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_set_fill_rule(handle, value);
		#end

		return value;
	}

	@:noCompletion private function get_fontFace():CairoFontFace
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_get_font_face(handle);
		#end

		return cast 0;
	}

	@:noCompletion private function set_fontFace(value:CairoFontFace):CairoFontFace
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_set_font_face(handle, value);
		#end

		return value;
	}

	@:noCompletion private function get_fontOptions():CairoFontOptions
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_get_font_options(handle);
		#else
		return null;
		#end
	}

	@:noCompletion private function set_fontOptions(value:CairoFontOptions):CairoFontOptions
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_set_font_options(handle, value);
		#end

		return value;
	}

	@:noCompletion private function get_groupTarget():CairoSurface
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_get_group_target(handle);
		#else
		return cast 0;
		#end
	}

	@:noCompletion private function get_hasCurrentPoint():Bool
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_has_current_point(handle);
		#end

		return false;
	}

	@:noCompletion private function get_lineCap():CairoLineCap
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_get_line_cap(handle);
		#end

		return 0;
	}

	@:noCompletion private function set_lineCap(value:CairoLineCap):CairoLineCap
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_set_line_cap(handle, value);
		#end

		return value;
	}

	@:noCompletion private function get_lineJoin():CairoLineJoin
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_get_line_join(handle);
		#end

		return 0;
	}

	@:noCompletion private function set_lineJoin(value:CairoLineJoin):CairoLineJoin
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_set_line_join(handle, value);
		#end

		return value;
	}

	@:noCompletion private function get_lineWidth():Float
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_get_line_width(handle);
		#end

		return 0;
	}

	@:noCompletion private function set_lineWidth(value:Float):Float
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_set_line_width(handle, value);
		#end

		return value;
	}

	@:noCompletion private function get_matrix():Matrix3
	{
		#if (lime_cffi && lime_cairo && !macro)
		#if hl
		return NativeCFFI.lime_cairo_get_matrix(handle, new CairoMatrix3());
		#else
		var values = haxe.io.Bytes.alloc(48);
		NativeCFFI.lime_cairo_get_matrix(handle, values);
		return new Matrix3(values.getDouble(0), values.getDouble(8), values.getDouble(16), values.getDouble(24), values.getDouble(32),
			values.getDouble(40));
		#end
		#end

		return null;
	}

	@:noCompletion private function set_matrix(value:Matrix3):Matrix3
	{
		#if (lime_cffi && lime_cairo && !macro)
		#if hl
		NativeCFFI.lime_cairo_set_matrix(handle, value.toCairoMatrix3());
		#else
		NativeCFFI.lime_cairo_set_matrix(handle, value.a, value.b, value.c, value.d, value.tx, value.ty);
		// NativeCFFI.lime_cairo_set_matrix (handle, value);
		#end
		#end

		return value;
	}

	@:noCompletion private function get_miterLimit():Float
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_get_miter_limit(handle);
		#end

		return 0;
	}

	@:noCompletion private function set_miterLimit(value:Float):Float
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_set_miter_limit(handle, value);
		#end

		return value;
	}

	#if (haxe_ver < "4.0.0")
	@:noCompletion private function get_operator():CairoOperator
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_get_operator(handle);
		#end

		return cast 0;
	}

	@:noCompletion private function set_operator(value:CairoOperator):CairoOperator
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_set_operator(handle, value);
		#end

		return value;
	}
	#end

	@:noCompletion private function get_source():CairoPattern
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_get_source(handle);
		#end

		return cast 0;
	}

	@:noCompletion private function set_source(value:CairoPattern):CairoPattern
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_set_source(handle, value);
		#end

		return value;
	}

	@:noCompletion private function get_target():CairoSurface
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_get_target(handle);
		#else
		return cast 0;
		#end
	}

	@:noCompletion private function get_tolerance():Float
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_get_tolerance(handle);
		#else
		return 0;
		#end
	}

	@:noCompletion private function set_tolerance(value:Float):Float
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_set_tolerance(handle, value);
		#end

		return value;
	}

	private static function get_version():Int
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_version();
		#else
		return 0;
		#end
	}

	private static function get_versionString():String
	{
		#if (lime_cffi && lime_cairo && !macro)
		return CFFI.stringValue(NativeCFFI.lime_cairo_version_string());
		#else
		return "";
		#end
	}
}
#end
