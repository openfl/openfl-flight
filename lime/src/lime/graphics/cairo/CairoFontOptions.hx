package lime.graphics.cairo;

#if (hl || cpp)
import lime._internal.flight.CairoImageContext.NativeCairoFontOptions;
import lime.system.CFFIPointer;

abstract CairoFontOptions(CFFIPointer) from CFFIPointer to CFFIPointer
{
	public var antialias(get, set):CairoAntialias;
	public var hintMetrics(get, set):CairoHintMetrics;
	public var hintStyle(get, set):CairoHintStyle;
	public var subpixelOrder(get, set):CairoSubpixelOrder;

	public function new()
	{
		this = cast NativeCairoFontOptions.create();
	}

	private inline function options():NativeCairoFontOptions return cast this;

	private function get_antialias():CairoAntialias return options().get(ANTIALIAS);
	private function set_antialias(value:CairoAntialias):CairoAntialias
	{
		options().set(ANTIALIAS, value);
		return value;
	}

	private function get_hintMetrics():CairoHintMetrics return options().get(HINT_METRICS);
	private function set_hintMetrics(value:CairoHintMetrics):CairoHintMetrics
	{
		options().set(HINT_METRICS, value);
		return value;
	}

	private function get_hintStyle():CairoHintStyle return options().get(HINT_STYLE);
	private function set_hintStyle(value:CairoHintStyle):CairoHintStyle
	{
		options().set(HINT_STYLE, value);
		return value;
	}

	private function get_subpixelOrder():CairoSubpixelOrder return options().get(SUBPIXEL_ORDER);
	private function set_subpixelOrder(value:CairoSubpixelOrder):CairoSubpixelOrder
	{
		options().set(SUBPIXEL_ORDER, value);
		return value;
	}
}
#elseif ((js && html5) || eval || neko)
import lime.system.CFFIPointer;

@:access(lime._internal.backend.native.NativeCFFI)
abstract CairoFontOptions(CFFIPointer) from CFFIPointer to CFFIPointer
{
	public var antialias(get, set):CairoAntialias;
	public var hintMetrics(get, set):CairoHintMetrics;
	public var hintStyle(get, set):CairoHintStyle;
	public var subpixelOrder(get, set):CairoSubpixelOrder;

	public function new()
	{
		this = null;
	}

	// Get & Set Methods
	@:noCompletion private function get_antialias():CairoAntialias return cast 0;

	@:noCompletion private function set_antialias(value:CairoAntialias):CairoAntialias return value;

	@:noCompletion private function get_hintMetrics():CairoHintMetrics return cast 0;

	@:noCompletion private function set_hintMetrics(value:CairoHintMetrics):CairoHintMetrics return value;

	@:noCompletion private function get_hintStyle():CairoHintStyle return cast 0;

	@:noCompletion private function set_hintStyle(value:CairoHintStyle):CairoHintStyle return value;

	@:noCompletion private function get_subpixelOrder():CairoSubpixelOrder return cast 0;

	@:noCompletion private function set_subpixelOrder(value:CairoSubpixelOrder):CairoSubpixelOrder return value;
}
#else
// Off the targets above, Lime 8.4.0's own declarations
#if (!lime_doc_gen || native)
import lime._internal.backend.native.NativeCFFI;
import lime.system.CFFIPointer;
import lime.text.Font;

@:access(lime._internal.backend.native.NativeCFFI)
abstract CairoFontOptions(CFFIPointer) from CFFIPointer to CFFIPointer
{
	public var antialias(get, set):CairoAntialias;
	public var hintMetrics(get, set):CairoHintMetrics;
	public var hintStyle(get, set):CairoHintStyle;
	public var subpixelOrder(get, set):CairoSubpixelOrder;

	public function new()
	{
		#if (lime_cffi && lime_cairo && !macro)
		this = NativeCFFI.lime_cairo_font_options_create();
		#else
		this = null;
		#end
	}

	// Get & Set Methods
	@:noCompletion private function get_antialias():CairoAntialias
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_font_options_get_antialias(this);
		#end

		return cast 0;
	}

	@:noCompletion private function set_antialias(value:CairoAntialias):CairoAntialias
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_font_options_set_antialias(this, value);
		#end

		return value;
	}

	@:noCompletion private function get_hintMetrics():CairoHintMetrics
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_font_options_get_hint_metrics(this);
		#end

		return cast 0;
	}

	@:noCompletion private function set_hintMetrics(value:CairoHintMetrics):CairoHintMetrics
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_font_options_set_hint_metrics(this, value);
		#end

		return value;
	}

	@:noCompletion private function get_hintStyle():CairoHintStyle
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_font_options_get_hint_style(this);
		#end

		return cast 0;
	}

	@:noCompletion private function set_hintStyle(value:CairoHintStyle):CairoHintStyle
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_font_options_set_hint_style(this, value);
		#end

		return value;
	}

	@:noCompletion private function get_subpixelOrder():CairoSubpixelOrder
	{
		#if (lime_cffi && lime_cairo && !macro)
		return NativeCFFI.lime_cairo_font_options_get_subpixel_order(this);
		#end

		return cast 0;
	}

	@:noCompletion private function set_subpixelOrder(value:CairoSubpixelOrder):CairoSubpixelOrder
	{
		#if (lime_cffi && lime_cairo && !macro)
		NativeCFFI.lime_cairo_font_options_set_subpixel_order(this, value);
		#end

		return value;
	}
}
#end
#end
