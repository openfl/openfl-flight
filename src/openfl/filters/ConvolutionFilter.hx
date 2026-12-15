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
		// Flash: a matrixX by matrixY kernel (up to 15x15), divisor 0 acting as 1, bias in channel units,
		// and outside samples clamped to the edge or taken as color and alpha.
		final width = matrixX < 0 ? 0 : matrixX > 15 ? 15 : matrixX;
		final height = matrixY < 0 ? 0 : matrixY > 15 ? 15 : matrixY;
		if (__matrix == null || width == 0 || height == 0) return null;
		// Flight's GPU convolution holds at most 49 weights; larger Flash kernels need the Flight patch.
		if (width * height > 49) return null;
		final finite = (value:Float) -> Math.isFinite(value) ? value : 0.0;
		// Flight's effect rows start at the bottom of the render target, so Flash's top row goes last.
		final rows = [for (row in 0...height) height - 1 - row];
		final weights = [for (row in rows) for (column in 0...width)
			row * width + column < __matrix.length ? finite(__matrix[row * width + column]) : 0.0];
		return {
			kind: "ConvolutionEffect",
			matrixX: width,
			matrixY: height,
			matrix: weights,
			divisor: Math.isFinite(divisor) && divisor != 0 ? divisor : 1.0,
			bias: finite(bias),
			preserveAlpha: preserveAlpha,
			clamp: clamp,
			color: BitmapFilter.__flightColor(color, finite(alpha))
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
		// Flash accepts any matrixX by matrixY kernel; OpenFL 9.5.2 only accepted 3x3.
		if (value == null) value = [0, 0, 0, 0, 1, 0, 0, 0, 0];
		__matrix = value;
		__syncFlightEffect();
		return value;
	}
}
#else
typedef ConvolutionFilter = flash.filters.ConvolutionFilter;
#end
