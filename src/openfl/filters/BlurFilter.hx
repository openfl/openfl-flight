package openfl.filters;

#if !flash
import openfl.geom.Rectangle;
#if !(flight >= "0.6.0" && (hl || cpp))
#if openfl_flight_web
import flight.esm.Effects as FlightEffects;
#else
import flight.Effects as FlightEffects;
#end
#end

/** Applies a horizontal and vertical blur to display or bitmap content. **/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:final class BlurFilter extends BitmapFilter
{
	public var blurX(get, set):Float;
	public var blurY(get, set):Float;
	public var quality(get, set):Int;

	@:noCompletion private var __blurX:Float;
	@:noCompletion private var __blurY:Float;
	@:noCompletion private var __horizontalPasses:Int;
	@:noCompletion private var __quality:Int;
	@:noCompletion private var __verticalPasses:Int;

	public function new(blurX:Float = 4, blurY:Float = 4, quality:Int = 1)
	{
		super();
		this.blurX = blurX;
		this.blurY = blurY;
		this.quality = quality;
		__needSecondBitmapData = true;
		__preserveObject = false;
		__renderDirty = true;
		__syncFlightEffect();
	}

	public override function clone():BitmapFilter
	{
		return new BlurFilter(__blurX, __blurY, __quality);
	}

	#if !(flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private override function __syncFlightEffect():Void
	{
		__flightEffect = cast FlightEffects.createBlurEffect({blurX: __blurX, blurY: __blurY});
	}
	#end

	@:noCompletion private override function __getCSSFilter():String
	{
		var radius = Math.max(0, (__blurX + __blurY) / 2);
		return radius > 0 ? 'blur(' + radius + 'px)' : null;
	}

	@:noCompletion private override function __expandFlightBounds(bounds:Rectangle):Void
	{
		// Flight samples each axis through three standard deviations.
		final x = __blurX > 0 ? Math.fceil(__blurX * 3) + 2 : 0;
		final y = __blurY > 0 ? Math.fceil(__blurY * 3) + 2 : 0;
		bounds.x -= x;
		bounds.y -= y;
		bounds.width += x * 2;
		bounds.height += y * 2;
	}

	@:noCompletion private inline function __padFor(value:Float):Int
	{
		if (value <= 0) return 0;
		var passes = __quality > 0 ? __quality : 1;
		#if ((!lime_flight && lime) || harness_compare || openfl_flight_native_host)
		var reach = value * passes * 3.0;
		#else
		var reach = value;
		#end
		return Std.int(Math.ceil(reach)) + 2;
	}

	@:noCompletion private inline function get_blurX():Float return __blurX;
	@:noCompletion private function set_blurX(value:Float):Float
	{
		if (value != __blurX)
		{
			__blurX = value;
			__renderDirty = true;
			var padding = __padFor(value);
			__leftExtension = padding;
			__rightExtension = padding;
			__syncFlightEffect();
		}
		return value;
	}
	@:noCompletion private inline function get_blurY():Float return __blurY;
	@:noCompletion private function set_blurY(value:Float):Float
	{
		if (value != __blurY)
		{
			__blurY = value;
			__renderDirty = true;
			var padding = __padFor(value);
			__topExtension = padding;
			__bottomExtension = padding;
			__syncFlightEffect();
		}
		return value;
	}
	@:noCompletion private inline function get_quality():Int return __quality;
	@:noCompletion private function set_quality(value:Int):Int
	{
		__horizontalPasses = __blurX <= 0 ? 0 : Math.round(__blurX * (value / 4)) + 1;
		__verticalPasses = __blurY <= 0 ? 0 : Math.round(__blurY * (value / 4)) + 1;
		__numShaderPasses = __horizontalPasses + __verticalPasses;
		if (value != __quality) __renderDirty = true;
		__quality = value;
		set_blurX(__blurX);
		set_blurY(__blurY);
		__syncFlightEffect();
		return __quality;
	}
}
#else
typedef BlurFilter = flash.filters.BlurFilter;
#end
