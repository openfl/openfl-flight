package openfl.filters;

#if !flash
import openfl.display.BitmapData;
#if (openfl_flight_web || openfl_flight_desktop_filters)
import openfl.display.BitmapDataChannel;
import openfl.display3D.Context3DTextureFilter;
#end
import openfl.geom.Point;

/** Uses bitmap channels to displace pixels in display or bitmap content. **/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:access(openfl.display.BitmapData)
@:final class DisplacementMapFilter extends BitmapFilter
{
	public var alpha(get, set):Float;
	public var color(get, set):Int;
	public var componentX(get, set):Int;
	public var componentY(get, set):Int;
	public var mapBitmap(get, set):BitmapData;
	public var mapPoint(get, set):Point;
	public var mode(get, set):DisplacementMapFilterMode;
	public var scaleX(get, set):Float;
	public var scaleY(get, set):Float;

	@:noCompletion private var __alpha:Float;
	@:noCompletion private var __color:Int;
	@:noCompletion private var __componentX:Int;
	@:noCompletion private var __componentY:Int;
	@:noCompletion private var __mapBitmap:BitmapData;
	@:noCompletion private var __mapPoint:Point;
	@:noCompletion private var __mode:DisplacementMapFilterMode;
	@:noCompletion private var __scaleX:Float;
	@:noCompletion private var __scaleY:Float;
	#if (openfl_flight_web || openfl_flight_desktop_filters)
	private var __flightMap:BitmapData;
	private var __flightValues:Array<Float>;
	private var __flightPasses:Array<BitmapFilter>;
	#end

	public function new(mapBitmap:BitmapData = null, mapPoint:Point = null, componentX:Int = 0, componentY:Int = 0, scaleX:Float = 0.0, scaleY:Float = 0.0,
			mode:DisplacementMapFilterMode = WRAP, color:Int = 0, alpha:Float = 0.0)
	{
		super();
		__mapBitmap = mapBitmap;
		__mapPoint = mapPoint != null ? mapPoint : new Point();
		__componentX = componentX;
		__componentY = componentY;
		__scaleX = scaleX;
		__scaleY = scaleY;
		__mode = mode;
		__color = color;
		__alpha = alpha;
		__needSecondBitmapData = true;
		__preserveObject = false;
		__renderDirty = true;
		__numShaderPasses = 1;
	}

	public override function clone():BitmapFilter
	{
		return new DisplacementMapFilter(__mapBitmap, __mapPoint.clone(), __componentX, __componentY, __scaleX, __scaleY, __mode, __color, __alpha);
	}

	#if (openfl_flight_web || openfl_flight_desktop_filters)
	@:noCompletion private override function __getFlightPasses():Array<BitmapFilter>
	{
		final bitmap = __mapBitmap;
		if (bitmap == null || bitmap.__flightBitmap == null || bitmap.width == 0 || bitmap.height == 0) return [];

		final offsetX = (__mapPoint == null ? 0 : __mapPoint.x) / bitmap.width;
		final offsetY = (__mapPoint == null ? 0 : __mapPoint.y) / bitmap.height;
		final scaleX = __scaleX / bitmap.width;
		final scaleY = __scaleY / bitmap.height;
		final channelX = __mapChannel(__componentX);
		final channelY = __mapChannel(__componentY);
		final edgeMode = __edgeMode(__mode);
		final edgeAlpha = Math.isNaN(__alpha) ? 0.0 : Math.max(0, Math.min(1, __alpha));
		if (__flightMap == bitmap && __flightValues[0] == offsetX && __flightValues[1] == offsetY
			&& __flightValues[2] == scaleX && __flightValues[3] == scaleY && __flightValues[4] == channelX && __flightValues[5] == channelY
			&& __flightValues[6] == edgeMode && __flightValues[7] == __color && __flightValues[8] == edgeAlpha)
			return __flightPasses;

		final horizontal = [0.0, 0, 0, 0];
		final vertical = [0.0, 0, 0, 0];
		horizontal[channelX] = scaleX;
		vertical[channelY] = scaleY;
		final shader = new OpenFLDisplacementShader();
		final data = shader.data;
		data.openfl_Texture.filter = Context3DTextureFilter.LINEAR;
		data.mapTexture.input = bitmap;
		data.mapOffset.value = [offsetX, offsetY];
		data.horizontal.value = horizontal;
		data.vertical.value = vertical;
		// Flash's edge modes for a displaced position outside the filtered image.
		data.edgeMode.value = [edgeMode];
		data.edgeColor.value = [(__color >>> 16 & 255) / 255 * edgeAlpha, (__color >>> 8 & 255) / 255 * edgeAlpha, (__color & 255) / 255 * edgeAlpha,
			edgeAlpha];
		__flightMap = bitmap;
		__flightValues = [offsetX, offsetY, scaleX, scaleY, channelX, channelY, edgeMode, __color, edgeAlpha];
		return __flightPasses = [new ShaderFilter(shader)];
	}

	/** WRAP 0, CLAMP 1, IGNORE 2, COLOR 3, as the displacement shader and the CPU kernel read them. **/
	@:noCompletion private static function __edgeMode(mode:DisplacementMapFilterMode):Int
	{
		return switch (mode)
		{
			case CLAMP: 1;
			case IGNORE: 2;
			case COLOR: 3;
			default: 0;
		};
	}

	@:noCompletion private static function __mapChannel(channel:Int):Int
	{
		return switch (channel)
		{
			case BitmapDataChannel.RED: 0;
			case BitmapDataChannel.GREEN: 1;
			case BitmapDataChannel.BLUE: 2;
			default: 3;
		};
	}
	#end

	@:noCompletion private inline function get_alpha():Float return __alpha;
	@:noCompletion private function set_alpha(value:Float):Float { __alpha = value; return value; }
	@:noCompletion private inline function get_color():Int return __color;
	@:noCompletion private function set_color(value:Int):Int { __color = value; return value; }
	@:noCompletion private inline function get_componentX():Int return __componentX;
	@:noCompletion private function set_componentX(value:Int):Int { __componentX = value; return value; }
	@:noCompletion private inline function get_componentY():Int return __componentY;
	@:noCompletion private function set_componentY(value:Int):Int { __componentY = value; return value; }
	@:noCompletion private inline function get_mapBitmap():BitmapData return __mapBitmap;
	@:noCompletion private function set_mapBitmap(value:BitmapData):BitmapData
	{
		#if (openfl_flight_web || openfl_flight_desktop_filters)
		if (value != __mapBitmap)
		{
			__flightMap = null;
			__flightValues = null;
			__flightPasses = null;
		}
		#end
		return __mapBitmap = value;
	}
	@:noCompletion private inline function get_mapPoint():Point return __mapPoint;
	@:noCompletion private function set_mapPoint(value:Point):Point return __mapPoint = value;
	@:noCompletion private inline function get_mode():DisplacementMapFilterMode return __mode;
	@:noCompletion private function set_mode(value:DisplacementMapFilterMode):DisplacementMapFilterMode { __mode = value; return value; }
	@:noCompletion private inline function get_scaleX():Float return __scaleX;
	@:noCompletion private function set_scaleX(value:Float):Float { __scaleX = value; return value; }
	@:noCompletion private inline function get_scaleY():Float return __scaleY;
	@:noCompletion private function set_scaleY(value:Float):Float { __scaleY = value; return value; }
}

#if (openfl_flight_web || openfl_flight_desktop_filters)
private class OpenFLDisplacementShader extends BitmapFilterShader
{
	@:glFragmentSource("
		varying vec2 openfl_TextureCoordv;
		uniform sampler2D openfl_Texture;
		uniform sampler2D mapTexture;
		uniform vec2 mapOffset;
		uniform vec4 horizontal;
		uniform vec4 vertical;
		uniform float edgeMode;
		uniform vec4 edgeColor;
		void main() {
			vec2 uv = openfl_TextureCoordv;
			// The reference shader applies its vertical offset in render-target coordinates.
			vec4 mapColor = texture2D(mapTexture, uv - vec2(mapOffset.x, -mapOffset.y));
			vec4 channels = (mapColor - vec4(0.5, 0.5, 0.0, 0.0)) * vec4(mapColor.aa, 1.0, 1.0);
			vec2 shift = vec2(dot(channels, horizontal), -dot(channels, vertical));
			vec2 sampleUV = uv + shift;
			// Flash's modes for a displaced position outside the image: wrap to the other side, clamp to the edge
			// (the edge-clamped sampler), keep the undisplaced pixel, or substitute color and alpha.
			if (sampleUV.x < 0.0 || sampleUV.y < 0.0 || sampleUV.x > 1.0 || sampleUV.y > 1.0) {
				if (edgeMode < 0.5) sampleUV = fract(sampleUV);
				else if (edgeMode > 2.5) { gl_FragColor = edgeColor; return; }
				else if (edgeMode > 1.5) sampleUV = uv;
			}
			gl_FragColor = texture2D(openfl_Texture, sampleUV);
		}")
	public function new()
	{
		super();
	}
}
#end
#else
typedef DisplacementMapFilter = flash.filters.DisplacementMapFilter;
#end
