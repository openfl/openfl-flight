package openfl.filters;

#if !flash
#if !(flight >= "0.6.0" && (hl || cpp))
#if openfl_flight_web
import flight.esm.Effects as FlightEffects;
#else
import flight.Effects as FlightEffects;
#end
#end

/** Applies a matrix convolution to display or bitmap content. **/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class ConvolutionFilter extends BitmapFilter
{
	public var alpha:Float;
	public var bias:Float;
	public var clamp:Bool;
	public var color:Int;
	public var divisor:Float;
	public var matrix(get, set):Array<Float>;
	public var matrixX:Int;
	public var matrixY:Int;
	public var preserveAlpha:Bool;

	@:noCompletion private var __matrix:Array<Float>;

	public function new(matrixX:Int = 0, matrixY:Int = 0, matrix:Array<Float> = null, divisor:Float = 1.0, bias:Float = 0.0, preserveAlpha:Bool = true,
			clamp:Bool = true, color:Int = 0, alpha:Float = 0.0)
	{
		super();
		this.matrixX = matrixX;
		this.matrixY = matrixY;
		__matrix = matrix;
		this.divisor = divisor;
		this.bias = bias;
		this.preserveAlpha = preserveAlpha;
		this.clamp = clamp;
		this.color = color;
		this.alpha = alpha;
		__numShaderPasses = 1;
		__syncFlightEffect();
	}

	public override function clone():BitmapFilter
	{
		return new ConvolutionFilter(matrixX, matrixY, __matrix, divisor, bias, preserveAlpha, clamp, color, alpha);
	}

	@:noCompletion private function __flightOptions()
	{
		if (__matrix == null || __matrix.length < 9) return null;
		return {
			kind: "ConvolutionEffect",
			matrixX: 3,
			matrixY: 3,
			matrix: __matrix.slice(0, 9),
			divisor: divisor > 0 ? divisor : 1.0,
			// OpenFL 9.5.2 adds bias to normalized channels. Flight takes byte-range bias.
			bias: bias * 255,
			preserveAlpha: preserveAlpha,
			// The reference shader samples the cached texture with clamped addressing.
			clamp: true,
			color: 0.0
		};
	}

	#if !(flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private override function __syncFlightEffect():Void
	{
		final options = __flightOptions();
		__flightEffect = options == null ? null : cast FlightEffects.createConvolutionEffect(options);
	}
	#end

	@:noCompletion private inline function get_matrix():Array<Float> return __matrix;
	@:noCompletion private function set_matrix(value:Array<Float>):Array<Float>
	{
		if (value == null) value = [0, 0, 0, 0, 1, 0, 0, 0, 0];
		if (value.length != 9) throw "Only a 3x3 matrix is supported";
		__matrix = value;
		__syncFlightEffect();
		return value;
	}
}
#else
typedef ConvolutionFilter = flash.filters.ConvolutionFilter;
#end
