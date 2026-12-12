package openfl.filters;

#if !flash
import openfl.display.BlendMode;
import openfl.display.BitmapData;
#if !(flight >= "0.6.0" && (hl || cpp))
import openfl.display.DisplayObjectRenderer;
import openfl.display.Shader;
#if openfl_flight_web
import flight.esm.types.effects_contract.Types.Effect as RenderEffect;
import flight.esm.types.adjustments_contract.Types.Adjustment;
#else
import flight.types.RenderEffect;
import flight.types.Adjustment;
#end
#end
import openfl.geom.Point;
import openfl.geom.Rectangle;

/**
	The BitmapFilter class is the base class for all image filter effects.

	The BevelFilter, BlurFilter, ColorMatrixFilter, ConvolutionFilter,
	DisplacementMapFilter, DropShadowFilter, GlowFilter, GradientBevelFilter,
	and GradientGlowFilter classes all extend the BitmapFilter class. You can
	apply these filter effects to any display object.

	You can neither directly instantiate nor extend BitmapFilter.
**/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class BitmapFilter
{
	#if !(flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private var __flightEffect:RenderEffect;
	#end
	@:noCompletion private var __bottomExtension:Int;
	@:noCompletion private var __leftExtension:Int;
	@:noCompletion private var __needSecondBitmapData:Bool;
	@:noCompletion private var __numShaderPasses:Int;
	@:noCompletion private var __preserveObject:Bool;
	@:noCompletion private var __renderDirty:Bool;
	#if (openfl_flight_native_host && (hl || cpp))
	@:noCompletion private var __cairoRevision:Int = 0;
	#end
	@:noCompletion private var __rightExtension:Int;
	@:noCompletion private var __shaderBlendMode:BlendMode;
	@:noCompletion private var __smooth:Bool;
	@:noCompletion private var __topExtension:Int;

	public function new()
	{
		__bottomExtension = 0;
		__leftExtension = 0;
		__needSecondBitmapData = true;
		__numShaderPasses = 0;
		__preserveObject = false;
		__rightExtension = 0;
		__shaderBlendMode = NORMAL;
		__topExtension = 0;
		__smooth = true;
	}

	/**
		Returns a BitmapFilter object that is an exact copy of the original
		BitmapFilter object.

		@return A BitmapFilter object.
	**/
	public function clone():BitmapFilter
	{
		return new BitmapFilter();
	}

	// TODO (Flight): managed effect ownership and typed parameter setters for native filter synchronization.
	@:noCompletion private function __syncFlightEffect():Void {}
	#if !(flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private function __getFlightColorAdjustment():Adjustment return null;
	#end
	@:noCompletion private function __getCSSFilter():String return null;

	#if (openfl_flight_web || openfl_flight_desktop_filters)
	@:noCompletion private function __getFlightPasses():Array<BitmapFilter> return [this];
	#end

	@:noCompletion private function __expandFlightBounds(bounds:Rectangle):Void
	{
		bounds.x -= __leftExtension;
		bounds.y -= __topExtension;
		bounds.width += __leftExtension + __rightExtension;
		bounds.height += __topExtension + __bottomExtension;
	}

	@:noCompletion public static inline function __flightColor(color:Int, alpha:Float = 1):Float
	{
		return cast (((color & 0xFFFFFF) << 8) | Math.round(Math.min(1, Math.max(0, alpha)) * 255));
	}

	@:noCompletion private function __applyFilter(bitmapData:BitmapData, sourceBitmapData:BitmapData, sourceRect:Rectangle, destPoint:Point):BitmapData
	{
		return sourceBitmapData;
	}

	#if !(flight >= "0.6.0" && (hl || cpp))
	@:noCompletion private function __initShader(renderer:DisplayObjectRenderer, pass:Int, sourceBitmapData:BitmapData):Shader
	{
		// return renderer.__defaultShader;
		return null;
	}
	#end
}
#else
typedef BitmapFilter = flash.filters.BitmapFilter;
#end
