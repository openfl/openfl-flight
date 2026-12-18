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
	#if (openfl_flight_web || openfl_flight_desktop_filters)
	private var __flightMatrixValues:Array<Float>;
	private var __flightPasses:Array<BitmapFilter>;
	#end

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

	#if (openfl_flight_web || openfl_flight_desktop_filters)
	@:noCompletion private override function __getFlightPasses():Array<BitmapFilter>
	{
		if (!__hasFlightMatrix()) return [];
		if (__flightMatrixValues != null)
		{
			var changed = false;
			for (i in 0...20)
			{
				if (__matrix[i] == __flightMatrixValues[i]) continue;
				changed = true;
				break;
			}
			if (!changed) return __flightPasses;
		}

		final shader = new OpenFLColorMatrixShader();
		final data = shader.data;
		data.redRow.value = __matrix.slice(0, 4);
		data.greenRow.value = __matrix.slice(5, 9);
		data.blueRow.value = __matrix.slice(10, 14);
		data.alphaRow.value = __matrix.slice(15, 19);
		data.offsets.value = [for (row in 0...4) __matrix[row * 5 + 4] / 255.0];
		__flightMatrixValues = __matrix.copy();
		return __flightPasses = [new ShaderFilter(shader)];
	}
	#end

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

#if (openfl_flight_web || openfl_flight_desktop_filters)
private class OpenFLColorMatrixShader extends BitmapFilterShader
{
	@:glFragmentSource("
		varying vec2 openfl_TextureCoordv;
		uniform sampler2D openfl_Texture;
		uniform vec4 redRow;
		uniform vec4 greenRow;
		uniform vec4 blueRow;
		uniform vec4 alphaRow;
		uniform vec4 offsets;
		void main() {
			vec4 color = texture2D(openfl_Texture, openfl_TextureCoordv);
			if (color.a == 0.0) {
				gl_FragColor = vec4(0.0);
			} else {
				color = vec4(color.rgb / color.a, color.a);
				color = vec4(dot(redRow, color), dot(greenRow, color), dot(blueRow, color), dot(alphaRow, color)) + offsets;
				gl_FragColor = vec4(color.rgb * color.a, color.a);
			}
		}")
	public function new()
	{
		super();
	}
}
#end
#else
typedef ColorMatrixFilter = flash.filters.ColorMatrixFilter;
#end
