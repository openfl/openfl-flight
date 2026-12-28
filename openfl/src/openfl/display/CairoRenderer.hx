package openfl.display;

#if !flash
import openfl.geom.Matrix;
#if lime
import lime.graphics.cairo.Cairo;
import lime.graphics.cairo.CairoOperator;
import lime.graphics.CairoRenderContext;
import lime.math.Matrix3;
#end
#if (openfl_flight_native_host && (hl || cpp))
import lime._internal.flight.CairoImageContext;
#end

#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:allow(openfl.display)
class CairoRenderer extends DisplayObjectRenderer
{
	@SuppressWarnings("checkstyle:Dynamic")
	public var cairo:#if lime CairoRenderContext #else Dynamic #end;
	#if lime
	private final cairoMatrix = new Matrix3();
	#end

	@SuppressWarnings("checkstyle:Dynamic")
	@:noCompletion private function new(cairo:#if lime Cairo #else Dynamic #end)
	{
		super();
		this.cairo = cairo;
		#if lime __type = CAIRO; #else __type = "cairo"; #end
	}

	#if (lime && openfl_flight_native_host && (hl || cpp))
	// The renderer of a Cairo image context: Lime's Cairo over it, as stock's renderer holds the window's Cairo
	@:noCompletion private static function __forContext(context:CairoImageContext):CairoRenderer
	{
		return new CairoRenderer(__wrap(null, context));
	}

	@:noCompletion private static function __wrap(cairo:Cairo, context:CairoImageContext):Cairo
	{
		return context == null ? null : @:privateAccess Cairo.bindWindowSurface(cairo, context);
	}
	#end

	@SuppressWarnings("checkstyle:Dynamic")
	public function applyMatrix(transform:Matrix, cairo:#if lime Cairo #else Dynamic #end = null):Void
	{
		#if lime
		final context:Cairo = cairo == null ? this.cairo : cairo;
		if (context == null) return;
		final matrix = transform.clone();
		if (context == this.cairo && __worldTransform != null) matrix.concat(__worldTransform);
		if (__roundPixels)
		{
			matrix.tx = Math.round(matrix.tx);
			matrix.ty = Math.round(matrix.ty);
		}
		cairoMatrix.a = matrix.a;
		cairoMatrix.b = matrix.b;
		cairoMatrix.c = matrix.c;
		cairoMatrix.d = matrix.d;
		cairoMatrix.tx = matrix.tx;
		cairoMatrix.ty = matrix.ty;
		context.matrix = cairoMatrix;
		#end
	}

	@:noCompletion private function __renderDrawable(object:IBitmapDrawable):Void {}
	@:noCompletion private function __renderDrawableMask(object:IBitmapDrawable):Void {}

	@:noCompletion private override function __setBlendMode(value:BlendMode):Void
	{
		if (__overrideBlendMode != null) value = __overrideBlendMode;
		if (__blendMode == value) return;
		super.__setBlendMode(value);
		__setBlendModeCairo(cairo, value);
	}

	@SuppressWarnings("checkstyle:Dynamic")
	@:noCompletion private function __setBlendModeCairo(cairo:#if lime Cairo #else Dynamic #end, value:BlendMode):Void
	{
		#if lime
		if (cairo == null) return;
		final op = switch (value)
		{
			case ADD: 12;
			case MULTIPLY: 14;
			case SCREEN: 15;
			case OVERLAY: 16;
			case DARKEN: 17;
			case LIGHTEN: 18;
			case HARDLIGHT: 21;
			case DIFFERENCE: 23;
			default: 2;
		};
		cairo.setOperator(cast op);
		#end
	}
}
#else
typedef CairoRenderer = Dynamic;
#end
