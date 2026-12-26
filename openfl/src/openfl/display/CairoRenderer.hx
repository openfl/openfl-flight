package openfl.display;

#if !flash
import openfl.geom.Matrix;
#if (!lime_flight && lime)
import lime.graphics.cairo.Cairo;
import lime.graphics.cairo.CairoOperator;
import lime.graphics.CairoRenderContext;
import lime.math.Matrix3;
#elseif (openfl_flight_native_host && (hl || cpp))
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
	public var cairo:#if (!lime_flight && lime) CairoRenderContext #else Dynamic #end;
	#if (!lime_flight && lime)
	private final cairoMatrix = new Matrix3();
	#end

	@SuppressWarnings("checkstyle:Dynamic")
	@:noCompletion private function new(cairo:#if (!lime_flight && lime) Cairo #else Dynamic #end)
	{
		super();
		this.cairo = cast cairo;
		#if (!lime_flight && lime) __type = CAIRO; #else __type = "cairo"; #end
	}

	@SuppressWarnings("checkstyle:Dynamic")
	public function applyMatrix(transform:Matrix, cairo:#if (!lime_flight && lime) Cairo #else Dynamic #end = null):Void
	{
		#if ((!lime_flight && lime) || (openfl_flight_native_host && (hl || cpp)))
		final context = cairo == null ? this.cairo : cairo;
		final matrix = transform.clone();
		if (context == this.cairo && __worldTransform != null) matrix.concat(__worldTransform);
		if (__roundPixels)
		{
			matrix.tx = Math.round(matrix.tx);
			matrix.ty = Math.round(matrix.ty);
		}
		#if (!lime_flight && lime)
		cairoMatrix.a = matrix.a;
		cairoMatrix.b = matrix.b;
		cairoMatrix.c = matrix.c;
		cairoMatrix.d = matrix.d;
		cairoMatrix.tx = matrix.tx;
		cairoMatrix.ty = matrix.ty;
		context.matrix = cairoMatrix;
		#else
		final target:CairoImageContext = cast context;
		target.setMatrix(matrix.a, matrix.b, matrix.c, matrix.d, matrix.tx, matrix.ty);
		#end
		#end
	}

	@:noCompletion private function __renderDrawable(object:IBitmapDrawable):Void {}
	@:noCompletion private function __renderDrawableMask(object:IBitmapDrawable):Void {}

	@:noCompletion private override function __setBlendMode(value:BlendMode):Void
	{
		if (__overrideBlendMode != null) value = __overrideBlendMode;
		if (__blendMode == value) return;
		super.__setBlendMode(value);
		__setBlendModeCairo(cast cairo, value);
	}

	@SuppressWarnings("checkstyle:Dynamic")
	@:noCompletion private function __setBlendModeCairo(cairo:#if (!lime_flight && lime) Cairo #else Dynamic #end, value:BlendMode):Void
	{
		#if ((!lime_flight && lime) || (openfl_flight_native_host && (hl || cpp)))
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
		#if (!lime_flight && lime)
		cairo.setOperator(cast(op, CairoOperator));
		#else
		(cast cairo : CairoImageContext).setOperator(op);
		#end
		#end
	}
}
#else
typedef CairoRenderer = Dynamic;
#end
