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
#end
