package lime.graphics.cairo;

#if (hl || cpp)
import lime._internal.flight.CairoImageContext.NativeCairoPattern;
import lime.math.Matrix3;
import lime.system.CFFIPointer;

abstract CairoPattern(CFFIPointer) from CFFIPointer to CFFIPointer
{
	public var colorStopCount(get, never):Int;
	public var extend(get, set):CairoExtend;
	public var filter(get, set):CairoFilter;
	public var matrix(get, set):Matrix3;

	public function new(handle)
	{
		this = handle;
	}

	public function addColorStopRGB(offset:Float, r:Float, g:Float, b:Float):Void pattern().addColorStop(offset, r, g, b, 1);
	public function addColorStopRGBA(offset:Float, r:Float, g:Float, b:Float, a:Float):Void pattern().addColorStop(offset, r, g, b, a);

	public static function createForSurface(surface:CairoSurface):CairoPattern
		return cast NativeCairoPattern.forSurface((cast surface:CairoSurface.ImageSurfaceStorage).context);

	public static function createLinear(x0:Float, y0:Float, x1:Float, y1:Float):CairoPattern return cast NativeCairoPattern.linear(x0, y0, x1, y1);
	public static function createRadial(cx0:Float, cy0:Float, radius0:Float, cx1:Float, cy1:Float, radius1:Float):CairoPattern
		return cast NativeCairoPattern.radial(cx0, cy0, radius0, cx1, cy1, radius1);
	public static function createRGB(r:Float, g:Float, b:Float):CairoPattern return cast NativeCairoPattern.rgba(r, g, b, 1);
	public static function createRGBA(r:Float, g:Float, b:Float, a:Float):CairoPattern return cast NativeCairoPattern.rgba(r, g, b, a);

	private inline function pattern():NativeCairoPattern return cast this;

	private function get_colorStopCount():Int return pattern().colorStopCount();
	private function get_extend():CairoExtend return pattern().getExtend();
	private function set_extend(value:CairoExtend):CairoExtend
	{
		pattern().setExtend(value);
		return value;
	}
	private function get_filter():CairoFilter return pattern().getFilter();
	private function set_filter(value:CairoFilter):CairoFilter
	{
		pattern().setFilter(value);
		return value;
	}
	private function get_matrix():Matrix3
	{
		final values = pattern().getMatrix();
		return new Matrix3(values[0], values[1], values[2], values[3], values[4], values[5]);
	}
	private function set_matrix(value:Matrix3):Matrix3
	{
		pattern().setMatrix(value.a, value.b, value.c, value.d, value.tx, value.ty);
		return value;
	}
}
#elseif ((js && html5) || eval || neko)
import lime.math.Matrix3;
import lime.system.CFFIPointer;

@:access(lime._internal.backend.native.NativeCFFI)
abstract CairoPattern(CFFIPointer) from CFFIPointer to CFFIPointer
{
	public var colorStopCount(get, never):Int;
	public var extend(get, set):CairoExtend;
	public var filter(get, set):CairoFilter;
	public var matrix(get, set):Matrix3;

	public function new(handle)
	{
		this = handle;
	}

	public function addColorStopRGB(offset:Float, r:Float, g:Float, b:Float):Void {}

	public function addColorStopRGBA(offset:Float, r:Float, g:Float, b:Float, a:Float):Void {}

	public static function createForSurface(surface:CairoSurface):CairoPattern return cast 0;

	public static function createLinear(x0:Float, y0:Float, x1:Float, y1:Float):CairoPattern return cast 0;

	public static function createRadial(cx0:Float, cy0:Float, radius0:Float, cx1:Float, cy1:Float, radius1:Float):CairoPattern return cast 0;

	public static function createRGB(r:Float, g:Float, b:Float):CairoPattern return cast 0;

	public static function createRGBA(r:Float, g:Float, b:Float, a:Float):CairoPattern return cast 0;

	// Get & Set Methods
	@:noCompletion private function get_colorStopCount():Int return 0;

	@:noCompletion private function get_extend():CairoExtend return 0;

	@:noCompletion private function set_extend(value:CairoExtend):CairoExtend return value;

	@:noCompletion private function get_filter():CairoFilter return 0;

	@:noCompletion private function set_filter(value:CairoFilter):CairoFilter return value;

	@:noCompletion private function get_matrix():Matrix3 return null;

	@:noCompletion private function set_matrix(value:Matrix3):Matrix3 return value;
}
#else
// Off the targets above, Lime 8.4.0's own declarations
#if (!lime_doc_gen || lime_cairo)
import lime._internal.backend.native.NativeCFFI;
import lime.math.Matrix3;
import lime.system.CFFIPointer;

@:access(lime._internal.backend.native.NativeCFFI)
abstract CairoPattern(CFFIPointer) from CFFIPointer to CFFIPointer
{
	public var colorStopCount(get, never):Int;
	public var extend(get, set):CairoExtend;
	public var filter(get, set):CairoFilter;
	public var matrix(get, set):Matrix3;

	public function new(handle)
	{
		this = handle;
	}

	public function addColorStopRGB(offset:Float, r:Float, g:Float, b:Float):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_pattern_add_color_stop_rgb(this, offset, r, g, b);
		#end
	}

	public function addColorStopRGBA(offset:Float, r:Float, g:Float, b:Float, a:Float):Void
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_pattern_add_color_stop_rgba(this, offset, r, g, b, a);
		#end
	}

	public static function createForSurface(surface:CairoSurface):CairoPattern
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_pattern_create_for_surface(surface);
		#else
		return cast 0;
		#end
	}

	public static function createLinear(x0:Float, y0:Float, x1:Float, y1:Float):CairoPattern
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_pattern_create_linear(x0, y0, x1, y1);
		#else
		return cast 0;
		#end
	}

	public static function createRadial(cx0:Float, cy0:Float, radius0:Float, cx1:Float, cy1:Float, radius1:Float):CairoPattern
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_pattern_create_radial(cx0, cy0, radius0, cx1, cy1, radius1);
		#else
		return cast 0;
		#end
	}

	public static function createRGB(r:Float, g:Float, b:Float):CairoPattern
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_pattern_create_rgb(r, g, b);
		#else
		return cast 0;
		#end
	}

	public static function createRGBA(r:Float, g:Float, b:Float, a:Float):CairoPattern
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_pattern_create_rgba(r, g, b, a);
		#else
		return cast 0;
		#end
	}

	// Get & Set Methods
	@:noCompletion private function get_colorStopCount():Int
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_pattern_get_color_stop_count(this);
		#else
		return 0;
		#end
	}

	@:noCompletion private function get_extend():CairoExtend
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_pattern_get_extend(this);
		#else
		return 0;
		#end
	}

	@:noCompletion private function set_extend(value:CairoExtend):CairoExtend
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_pattern_set_extend(this, value);
		#end

		return value;
	}

	@:noCompletion private function get_filter():CairoFilter
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_pattern_get_filter(this);
		#else
		return 0;
		#end
	}

	@:noCompletion private function set_filter(value:CairoFilter):CairoFilter
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_pattern_set_filter(this, value);
		#end

		return value;
	}

	@:noCompletion private function get_matrix():Matrix3
	{
		#if (lime_cffi && lime_cairo && !macro)
		#if hl
		return NativeCFFI.lime_cairo_pattern_get_matrix(this, new CairoMatrix3());
		#else
		// Written into bytes of its own, rather than an object of boxed Floats
		var values = haxe.io.Bytes.alloc(48);
		NativeCFFI.lime_cairo_pattern_get_matrix(this, values);
		return new Matrix3(values.getDouble(0), values.getDouble(8), values.getDouble(16), values.getDouble(24), values.getDouble(32),
			values.getDouble(40));
		#end
		#else
		return null;
		#end
	}

	@:noCompletion private function set_matrix(value:Matrix3):Matrix3
	{
		#if (lime_cffi && lime_cairo && !macro)
		#if hl
		NativeCFFI.lime_cairo_pattern_set_matrix(this, value.toCairoMatrix3());
		#else
		NativeCFFI.lime_cairo_pattern_set_matrix(this, value.a, value.b, value.c, value.d, value.tx, value.ty);
		#end
		#end

		return value;
	}
}
#end
#end
