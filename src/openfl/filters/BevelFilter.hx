package openfl.filters;

#if !flash
import openfl.geom.Point;
#if !(flight >= "0.6.0" && (hl || cpp))
#if openfl_flight_web
import flight.esm.Effects as FlightEffects;
#else
import flight.Effects as FlightEffects;
#end
#end

/**
	Applies a highlight and shadow around display-object edges.

	@see `openfl.display.DisplayObject.filters`
	@see `openfl.display.BitmapData.applyFilter`
**/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:final class BevelFilter extends BitmapFilter
{
	public var blurX(get, set):Float;
	public var blurY(get, set):Float;
	public var distance(get, set):Float;
	public var angle(get, set):Float;
	public var highlightColor(get, set):UInt;
	public var highlightAlpha(get, set):Float;
	public var shadowColor(get, set):UInt;
	public var shadowAlpha(get, set):Float;
	public var quality(get, set):Int;
	public var strength(get, set):Float;
	public var type(get, set):String;
	public var knockout(get, set):Bool;

	@:noCompletion private var __angle:Float = 0;
	@:noCompletion private var __blurX:Float = 0;
	@:noCompletion private var __blurY:Float = 0;
	@:noCompletion private var __distance:Float = 0;
	@:noCompletion private var __highlightAlpha:Float = 0;
	@:noCompletion private var __highlightColor:UInt = 0;
	@:noCompletion private var __horizontalPasses:Int = 0;
	@:noCompletion private var __knockout:Bool = false;
	@:noCompletion private var __quality:Int = 0;
	@:noCompletion private var __shadowAlpha:Float = 0;
	@:noCompletion private var __shadowColor:UInt = 0;
	@:noCompletion private var __strength:Float = 0;
	@:noCompletion private var __type:String;
	@:noCompletion private var __verticalPasses:Int = 0;

	public function new(distance:Float = 4.0, angle:Float = 45, highlightColor:UInt = 0xFFFFFF, highlightAlpha:Float = 1.0, shadowColor:UInt = 0x000000,
			shadowAlpha:Float = 1.0, blurX:Float = 4.0, blurY:Float = 4.0, strength:Float = 1, quality:Int = 1, type:String = "inner", knockout:Bool = false)
	{
		super();
		this.distance = distance;
		this.angle = angle;
		this.highlightColor = highlightColor;
		this.highlightAlpha = highlightAlpha;
		this.shadowColor = shadowColor;
		this.shadowAlpha = shadowAlpha;
		this.blurX = blurX;
		this.blurY = blurY;
		this.quality = quality;
		this.strength = strength;
		this.knockout = knockout;
		this.type = type;
		__updateSize();
		__needSecondBitmapData = true;
		__preserveObject = true;
		__renderDirty = true;
		__syncFlightEffect();
	}

	public override function clone():BitmapFilter
	{
		return new BevelFilter(__distance, __angle, __highlightColor, __highlightAlpha, __shadowColor, __shadowAlpha, __blurX, __blurY, __strength, __quality,
			__type, __knockout);
	}

	#if !(flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private override function __syncFlightEffect():Void
	{
		__flightEffect = cast FlightEffects.createBevelEffect({
			distance: __distance,
			angle: __angle,
			highlightColor: BitmapFilter.__flightColor(cast __highlightColor),
			highlightAlpha: __highlightAlpha,
			shadowColor: BitmapFilter.__flightColor(cast __shadowColor),
			shadowAlpha: __shadowAlpha,
			blurX: __blurX,
			blurY: __blurY,
			strength: __strength,
			quality: __quality,
			bevelType: __type,
			sourceMode: __knockout ? "knockout" : "draw"
		});
	}
	#end

	@:noCompletion private inline function get_blurX():Float return __blurX;
	@:noCompletion private function set_blurX(value:Float):Float
	{
		__blurX = Math.max(0, Math.min(255, value));
		__renderDirty = true;
		__updateSize();
		__syncFlightEffect();
		return __blurX;
	}

	@:noCompletion private inline function get_blurY():Float return __blurY;
	@:noCompletion private function set_blurY(value:Float):Float
	{
		__blurY = Math.max(0, Math.min(255, value));
		__renderDirty = true;
		__updateSize();
		__syncFlightEffect();
		return __blurY;
	}

	@:noCompletion private inline function get_distance():Float return __distance;
	@:noCompletion private function set_distance(value:Float):Float { __distance = value; __renderDirty = true; __updateSize(); __syncFlightEffect(); return value; }
	@:noCompletion private inline function get_angle():Float return __angle;
	@:noCompletion private function set_angle(value:Float):Float { __angle = value; __renderDirty = true; __updateSize(); __syncFlightEffect(); return value; }
	@:noCompletion private inline function get_highlightColor():UInt return __highlightColor;
	@:noCompletion private function set_highlightColor(value:UInt):UInt
	{
		__highlightColor = value > 0xFFFFFF ? 0xFFFFFF : value;
		__syncFlightEffect();
		return __highlightColor;
	}

	@:noCompletion private inline function get_highlightAlpha():Float return __highlightAlpha;
	@:noCompletion private function set_highlightAlpha(value:Float):Float
	{
		__highlightAlpha = Math.max(0, Math.min(1, value));
		__syncFlightEffect();
		return __highlightAlpha;
	}

	@:noCompletion private inline function get_shadowColor():UInt return __shadowColor;
	@:noCompletion private function set_shadowColor(value:UInt):UInt
	{
		__shadowColor = value > 0xFFFFFF ? 0xFFFFFF : value;
		__syncFlightEffect();
		return __shadowColor;
	}

	@:noCompletion private inline function get_shadowAlpha():Float return __shadowAlpha;
	@:noCompletion private function set_shadowAlpha(value:Float):Float
	{
		__shadowAlpha = Math.max(0, Math.min(1, value));
		__syncFlightEffect();
		return __shadowAlpha;
	}

	@:noCompletion private inline function get_quality():Int return __quality;
	@:noCompletion private function set_quality(value:Int):Int
	{
		__quality = Std.int(Math.max(1, Math.min(15, value)));
		__horizontalPasses = __blurX <= 0 ? 0 : Math.round(__blurX * (__quality / 4));
		__verticalPasses = __blurY <= 0 ? 0 : Math.round(__blurY * (__quality / 4));
		__numShaderPasses = __horizontalPasses + __verticalPasses + 1;
		__syncFlightEffect();
		return __quality;
	}

	@:noCompletion private inline function get_strength():Float return __strength;
	@:noCompletion private function set_strength(value:Float):Float
	{
		__strength = Math.max(1, Math.min(255, value));
		__syncFlightEffect();
		return __strength;
	}

	@:noCompletion private inline function get_type():String return __type;
	@:noCompletion private function set_type(value:String):String
	{
		__type = value == "inner" || value == "outer" ? value : "full";
		__syncFlightEffect();
		return __type;
	}

	@:noCompletion private inline function get_knockout():Bool return __knockout;
	@:noCompletion private function set_knockout(value:Bool):Bool { __knockout = value; __syncFlightEffect(); return value; }

	@:noCompletion private function __getLightOffset():Point
	{
		final angle = Math.isFinite(__angle) ? __angle * (Math.PI / 180) : 0;
		final distance = Math.isFinite(__distance) ? __distance : 0;
		return new Point(Math.ffloor(Math.cos(angle) * distance + 0.5), Math.ffloor(Math.sin(angle) * distance + 0.5));
	}

	@:noCompletion private function __getRasterPadding():Point
	{
		final padding = __type == "inner" ? new Point() : __getLightOffset();
		padding.x = Math.abs(padding.x) + Math.ceil(__blurX);
		padding.y = Math.abs(padding.y) + Math.ceil(__blurY);
		return padding;
	}

	@:noCompletion private function __updateSize():Void
	{
		var offsetX = __type != "inner" ? Math.ceil(__distance * Math.cos(__angle * Math.PI / 180)) : 0;
		var offsetY = __type != "inner" ? Math.ceil(__distance * Math.sin(__angle * Math.PI / 180)) : 0;
		__topExtension = Math.ceil((offsetY < 0 ? -offsetY : 0) + __blurY);
		__bottomExtension = Math.ceil((offsetY > 0 ? offsetY : 0) + __blurY);
		__leftExtension = Math.ceil((offsetX < 0 ? -offsetX : 0) + __blurX);
		__rightExtension = Math.ceil((offsetX > 0 ? offsetX : 0) + __blurX);
	}
}
#else
typedef BevelFilter = flash.filters.BevelFilter;
#end
