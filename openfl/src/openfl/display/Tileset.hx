package openfl.display;

#if (!flash && !(flight >= "0.6.0" && (hl || cpp)))
#if (js && flight_esm && flight >= "0.6.0")
import flight.esm.Texture as FlightTexture;
import flight.esm.Textureatlas as FlightTextureAtlas;
import flight.esm.types.textureatlas_contract.Types.TextureAtlas as FlightTextureAtlasData;
#else
import flight.Texture as FlightTexture;
import flight.TextureAtlas as FlightTextureAtlas;
import flight.types.TextureAtlas as FlightTextureAtlasData;
#end
#end
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.Vector;

/**
	The Tileset class lets you specify logical rectangles within a larger
	BitmapData object, to be rendered using a Tilemap instance.

	The `Tileset()` constructor allows you to create a Tileset
	object that contains a reference to a BitmapData object. After you create a
	Tileset object, use the `addRect()` method to specify rectangles to be used
	for tile rendering.
**/
#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
#if !flash
@:access(openfl.display.BitmapData)
@:access(openfl.geom.Rectangle)
#end
class Tileset
{
	/**
		The BitmapData object being referenced.
	**/
	public var bitmapData(get, set):BitmapData;

	/**
		The rectangles contained in this Tileset, structured as a Vector object.

		You can use the Tileset `rectData` property alongside the Graphics
		`drawQuads` method as a convenient way of re-using a list of rectangles.
	**/
	public var rectData:Vector<Float>;

	/**
		Returns the number of rectangles defined in this Tileset.
	**/
	public var numRects(get, never):Int;

	@:noCompletion private var __bitmapData:BitmapData;
	@:noCompletion private var __data:Array<TileData>;
	#if (!flash && !(flight >= "0.6.0" && (hl || cpp)))
	@:noCompletion private var __flightAtlas:FlightTextureAtlasData;
	@:noCompletion private var __flightNearestAtlas:FlightTextureAtlasData;
	#end

	#if openfljs
	@:noCompletion private static function __init__()
	{
		untyped Object.defineProperties(Tileset.prototype, {
			"bitmapData": {
				get: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function () { return this.get_bitmapData (); }"),
				set: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function (v) { return this.set_bitmapData (v); }")
			},
			"numRects": {get: untyped #if haxe4 js.Syntax.code #else __js__ #end ("function () { return this.get_numRects (); }")}
		});
	}
	#end

	/**
		Creates a new Tileset instance.

		@param	bitmapData	A BitmapData object to reference
		@param	rects	An optional array of rectangles to define with the referenced BitmapData
	**/
	public function new(bitmapData:BitmapData, rects:Array<Rectangle> = null)
	{
		// TODO: Add support for adding uniform tile rectangles (margin, spacing, width, height)

		__bitmapData = bitmapData;
		rectData = new Vector<Float>();

		__data = new Array();
		#if (!flash && !(flight >= "0.6.0" && (hl || cpp)))
		__rebuildFlightAtlas();
		#end

		if (rects != null)
		{
			for (rect in rects)
			{
				addRect(rect);
			}
		}
	}

	/**
		Adds a new rectangle to this Tilemap object.

		@param	rect	A Rectangle represented a part of the referenced BitmapData object
		@returns	The assigned ID value for this new rectangle
	**/
	public function addRect(rect:Rectangle):Int
	{
		if (rect == null) return -1;

		rectData.push(rect.x);
		rectData.push(rect.y);
		rectData.push(rect.width);
		rectData.push(rect.height);

		var tileData = new TileData(rect);
		tileData.__update(__bitmapData);
		__data.push(tileData);
		#if (!flash && !(flight >= "0.6.0" && (hl || cpp)))
		FlightTextureAtlas.addTextureAtlasRegion(__flightAtlas, tileData.x, tileData.y, tileData.width, tileData.height);
		FlightTextureAtlas.addTextureAtlasRegion(__flightNearestAtlas, tileData.x, tileData.y, tileData.width, tileData.height);
		#end

		return __data.length - 1;
	}

	/**
		Duplicates an instance of a Tileset subclass.

		@return A new Tileset object that is identical to the original.
	**/
	public function clone():Tileset
	{
		var tileset = new Tileset(__bitmapData, null);
		var rect = new Rectangle();

		for (tileData in __data)
		{
			rect.setTo(tileData.x, tileData.y, tileData.width, tileData.height);
			tileset.addRect(rect);
		}

		return tileset;
	}

	/**
		Returns whether the current Tileset already has a rectangle
		defined that matches the dimensions of a specific rectangle
		object.

		@param	rect	A Rectangle object to compare against
		@returns	Whether the Tileset already contains the value of this rectangle
	**/
	public function hasRect(rect:Rectangle):Bool
	{
		for (tileData in __data)
		{
			if (rect.x == tileData.x && rect.y == tileData.y && rect.width == tileData.width && rect.height == tileData.height)
			{
				return true;
			}
		}

		return false;
	}

	/**
		Get the rectangle value associated with a specific tile ID.

		If the ID is invalid, then a `null` value will be returned.

		@param	id	A tile ID
		@return	A new Rectangle containing the tile source rectangle, or `null` if the
		tile ID does not exist in this Tileset
	**/
	public function getRect(id:Int):Rectangle
	{
		if (id < __data.length && id >= 0)
		{
			return new Rectangle(__data[id].x, __data[id].y, __data[id].width, __data[id].height);
		}

		return null;
	}

	/**
		Gets the tile ID associated with a specified rectangle
		value, if it is defined in the Tileset. This will return
		`null` if the rectangle value is not defined in the Tileset.

		@param	rect	A Rectangle object to compare against
		@returns	The defined tile ID, or `null` if the rectangle
		value is not present in this Tileset
	**/
	public function getRectID(rect:Rectangle):Null<Int>
	{
		var tileData:TileData;

		for (i in 0...__data.length)
		{
			tileData = __data[i];

			if (rect.x == tileData.x && rect.y == tileData.y && rect.width == tileData.width && rect.height == tileData.height)
			{
				return i;
			}
		}

		return null;
	}

	// Get & Set Methods
	@:noCompletion private function get_bitmapData():BitmapData
	{
		return __bitmapData;
	}

	@:noCompletion private function set_bitmapData(value:BitmapData):BitmapData
	{
		__bitmapData = value;

		for (data in __data)
		{
			data.__update(__bitmapData);
		}
		#if (!flash && !(flight >= "0.6.0" && (hl || cpp)))
		__rebuildFlightAtlas();
		#end

		return value;
	}

	@:noCompletion private function get_numRects():Int
	{
		return __data.length;
	}

	#if (!flash && !(flight >= "0.6.0" && (hl || cpp)))
	@:noCompletion private function __rebuildFlightAtlas():Void
	{
		var source = __bitmapData == null ? null : __bitmapData.__flightBitmap;
		var texture = source == null ? null : FlightTexture.createTexture2D({source: source, sampler: FlightTexture.createClampLinearSampler()});
		var nearestTexture = source == null ? null : FlightTexture.createTexture2D({source: source, sampler: FlightTexture.createPixelArtSampler()});
		__flightAtlas = FlightTextureAtlas.createTextureAtlas({texture: texture});
		__flightNearestAtlas = FlightTextureAtlas.createTextureAtlas({texture: nearestTexture});
		for (data in __data)
		{
			FlightTextureAtlas.addTextureAtlasRegion(__flightAtlas, data.x, data.y, data.width, data.height);
			FlightTextureAtlas.addTextureAtlasRegion(__flightNearestAtlas, data.x, data.y, data.width, data.height);
		}
	}
	#end
}

#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@SuppressWarnings("checkstyle:FieldDocComment")
@:allow(openfl.display.Tileset)
@:dox(hide)
@:noCompletion
class TileData
{
	public var height:Int;
	public var width:Int;
	public var x:Int;
	public var y:Int;
	public var __bitmapData:BitmapData;
	public var __uvHeight:Float;
	public var __uvWidth:Float;
	public var __uvX:Float;
	public var __uvY:Float;

	public function new(rect:Rectangle = null)
	{
		if (rect != null)
		{
			x = Std.int(rect.x);
			y = Std.int(rect.y);
			width = Std.int(rect.width);
			height = Std.int(rect.height);
		}
	}

	@:noCompletion private function __update(bitmapData:BitmapData):Void
	{
		if (bitmapData != null)
		{
			var bitmapWidth = bitmapData.width;
			var bitmapHeight = bitmapData.height;

			#if (openfl_power_of_two && !flash)
			var newWidth = 1;
			var newHeight = 1;

			while (newWidth < bitmapWidth)
			{
				newWidth <<= 1;
			}

			while (newHeight < bitmapHeight)
			{
				newHeight <<= 1;
			}

			bitmapWidth = newWidth;
			bitmapHeight = newHeight;
			#end

			__uvX = x / bitmapWidth;
			__uvY = y / bitmapHeight;
			__uvWidth = (x + width) / bitmapWidth;
			__uvHeight = (y + height) / bitmapHeight;

			#if flash
			__bitmapData = new BitmapData(width, height);
			__bitmapData.copyPixels(bitmapData, new Rectangle(x, y, width, height), new Point());
			#end
		}
	}
}
