package openfl.filters;

#if !flash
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
	#if (openfl_flight_web || openfl_flight_desktop_filters)
	private var __flightPasses:Array<BitmapFilter>;
	#end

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

	@:noCompletion private override function __syncFlightEffect():Void
	{
		#if !(flight >= "0.6.0" && (hl || cpp))
		__flightEffect = cast FlightEffects.createBlurEffect({blurX: __blurX, blurY: __blurY});
		#end
		#if (openfl_flight_web || openfl_flight_desktop_filters)
		__flightPasses = null;
		#end
	}

	#if (openfl_flight_web || openfl_flight_desktop_filters)
	@:noCompletion private override function __getFlightPasses():Array<BitmapFilter>
	{
		if (__flightPasses != null) return __flightPasses;
		__flightPasses = [];
		for (pass in 0...__numShaderPasses)
		{
			final horizontal = pass < __horizontalPasses;
			final axisPass = horizontal ? pass : pass - __horizontalPasses;
			final radius = (horizontal ? __blurX : __blurY) * Math.pow(0.5, axisPass >> 1);
			__flightPasses.push(__blurPass(horizontal ? radius : 0.0, horizontal ? 0.0 : radius));
		}
		return __flightPasses;
	}

	@:allow(openfl.filters.BevelFilter)
	@:access(openfl.filters.ShaderFilter)
	private static function __blurPass(x:Float, y:Float):ShaderFilter
	{
		final shader = new OpenFLBlurShader();
		shader.data.openfl_Texture.filter = openfl.display3D.Context3DTextureFilter.LINEAR;
		shader.data.radius.value = [x, y];
		final filter = new ShaderFilter(shader);
		#if openfl_flight_desktop_filters
		filter.__flightEffectKey = "openfl.blur";
		#end
		return filter;
	}
	#end

	@:noCompletion private override function __getCSSFilter():String
	{
		var radius = Math.max(0, (__blurX + __blurY) / 2);
		return radius > 0 ? 'blur(' + radius + 'px)' : null;
	}

	@:noCompletion private inline function __padFor(value:Float):Int
	{
		if (value <= 0) return 0;
		var passes = __quality > 0 ? __quality : 1;
		#if ((!lime_flight && lime) || harness_compare || openfl_flight_native_host || openfl_flight_web)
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

#if (openfl_flight_web || openfl_flight_desktop_filters)
private class OpenFLBlurShader extends BitmapFilterShader
{
	// OpenFL 9.5.2 samples seven texels at fractional radii on each axis.
	@:glFragmentSource("
		varying vec2 openfl_TextureCoordv;
		uniform sampler2D openfl_Texture;
		uniform vec2 radius;
		void main() {
			vec2 uv = openfl_TextureCoordv;
			vec2 stepUV = radius / vec2(textureSize(openfl_Texture, 0));
			gl_FragColor = texture2D(openfl_Texture, uv) * 0.39894
				+ (texture2D(openfl_Texture, uv - stepUV * 0.5) + texture2D(openfl_Texture, uv + stepUV * 0.5)) * 0.24197
				+ (texture2D(openfl_Texture, uv - stepUV * 0.75) + texture2D(openfl_Texture, uv + stepUV * 0.75)) * 0.05399
				+ (texture2D(openfl_Texture, uv - stepUV) + texture2D(openfl_Texture, uv + stepUV)) * 0.00443;
		}")
	public function new()
	{
		super();
	}
}
#end
#else
typedef BlurFilter = flash.filters.BlurFilter;
#end
