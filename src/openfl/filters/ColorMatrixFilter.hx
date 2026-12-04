package openfl.filters;

#if !flash
#if !(flight >= "0.6.0" && (hl || cpp))
#if openfl_flight_web
import flight.esm.Adjustments as FlightAdjustments;
import flight.esm.types.adjustments_contract.Types.Adjustment;
import flight.esm.types.adjustments_contract.Types.ColorMatrixAdjustment;
#else
import flight.Adjustments as FlightAdjustments;
import flight.types.Adjustment;
import flight.types.ColorMatrixAdjustment;
#end
#end

/** Applies a 4-by-5 color transform matrix to display or bitmap content. **/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:final class ColorMatrixFilter extends BitmapFilter
{
	public var matrix(get, set):Array<Float>;

	#if !(flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private var __flightAdjustment:ColorMatrixAdjustment;
	#end
	@:noCompletion private var __matrix:Array<Float>;

	public function new(matrix:Array<Float> = null)
	{
		super();
		this.matrix = matrix;
		__numShaderPasses = 1;
		__needSecondBitmapData = false;
	}

	public override function clone():BitmapFilter
	{
		return new ColorMatrixFilter(__matrix);
	}

	#if !(flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private override function __getFlightColorAdjustment():Adjustment
	{
		return cast __flightAdjustment;
	}
	#end

	@:noCompletion private function __hasFlightMatrix():Bool return __matrix.length == 20;

	@:noCompletion private function get_matrix():Array<Float>
	{
		return __matrix.copy();
	}

	@:noCompletion private function set_matrix(value:Array<Float>):Array<Float>
	{
		if (value == null)
		{
			value = [1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0];
		}
		__matrix = value;
		// TODO (Flight): managed effect ownership for the native color-matrix adjustment.
		#if !(flight >= "0.6.0" && (hl || cpp))
		__flightAdjustment = __hasFlightMatrix() ? FlightAdjustments.createColorMatrixAdjustment(#if openfl_flight_web new js.lib.Float32Array(__matrix) #else __matrix #end) : null;
		#end
		return value;
	}
}
#else
typedef ColorMatrixFilter = flash.filters.ColorMatrixFilter;
#end
