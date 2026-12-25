package openfl.display._internal;

#if openfl_flight_native_host
import haxe.io.Bytes;
import openfl.display.BitmapData;
import openfl.display.CapsStyle;
import openfl.display.GradientType;
import openfl.display.GraphicsPathWinding;
import openfl.display.InterpolationMethod;
import openfl.display.JointStyle;
import openfl.display.LineScaleMode;
import openfl.display.Shader;
import openfl.display.SpreadMethod;
import openfl.display.TriangleCulling;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;

#if hl
private typedef CommandBytes = hl.Bytes;
private typedef BitmapPointer = flight.Bitmap;
#else
private typedef CommandBytes = cpp.Star<cpp.UInt8>;
private typedef BitmapPointer = cpp.ConstStar<cpp.Void>;
#end

/** Appends OpenFL drawing commands to the native Flight Shape. **/
@:noCompletion
@:unreflective
class FlightDesktopGraphics
{
	public static var shaderPaint:(FlightDesktopNodeOwner, Shader, Matrix)->Void;
	public static var copyShaderPaint:(FlightDesktopNodeOwner, FlightDesktopNodeOwner)->Void;
	public static var clearShaderPaint:FlightDesktopNodeOwner->Void;

	public static function createShape():DisplayNode
	{
		final shape = flight.Shape.createShape();
		try command(shape, "initialize", []) catch (error:Dynamic)
		{
			shape.free();
			throw error;
		}
		return shape;
	}

	public static inline function clearShapeCommands(shape:DisplayNode):Void command(shape, "clear", []);

	#if openfl_flight_desktop_graphics_raster
	public static function rasterize(shape:DisplayNode, pixels:Bytes, width:Int, height:Int, matrix:Matrix):Bool
	{
		final data:CommandBytes = #if hl pixels.getData() #else cpp.Pointer.arrayElem(pixels.getData(), 0).ptr #end;
		return GraphicsAbi.rasterize(shape, data, pixels.length, width, height, matrix.a, matrix.b, matrix.c, matrix.d, matrix.tx, matrix.ty);
	}
	#end

	public static inline function copyShapeCommands(shape:DisplayNode, source:DisplayNode):Void
	{
		if (!GraphicsAbi.copy(shape, source)) throw new haxe.Exception("Flight could not copy the shape commands.");
	}

	public static function mapScale9(shape:DisplayNode, source:DisplayNode, grid:Rectangle, bounds:Rectangle, scaleX:Float, scaleY:Float,
			strokeX:Float, strokeY:Float):Bool
	{
		final nativeGrid = flight.Geometry.createRectangle(grid.x, grid.y, grid.width, grid.height);
		final nativeBounds = flight.Geometry.createRectangle(bounds.x, bounds.y, bounds.width, bounds.height);
		final mapped = GraphicsAbi.mapScale9(shape, source, nativeGrid, nativeBounds, scaleX, scaleY, strokeX, strokeY);
		flight.Geometry.freeRectangle(nativeBounds);
		flight.Geometry.freeRectangle(nativeGrid);
		return mapped;
	}

	#if openfl_flight_desktop_scale9_explain
	/** A test assertion on the scale9 mapping of `source`: 1 when Flight's nine-slice explanation reports every paint
		mapped and the mapping keeps every geometry command, triangle command and shader quad, 0 when Flight reports
		paint unmapped, -2 when the mapping loses geometry, -1 when Flight refuses the grid or scale. **/
	public static function explainScale9(source:DisplayNode, grid:Rectangle, bounds:Rectangle, scaleX:Float, scaleY:Float):Int
	{
		final nativeGrid = flight.Geometry.createRectangle(grid.x, grid.y, grid.width, grid.height);
		final nativeBounds = flight.Geometry.createRectangle(bounds.x, bounds.y, bounds.width, bounds.height);
		final result = GraphicsAbi.explainScale9(source, nativeGrid, nativeBounds, scaleX, scaleY);
		flight.Geometry.freeRectangle(nativeBounds);
		flight.Geometry.freeRectangle(nativeGrid);
		return result;
	}
	#end

	public static inline function copyActiveStyles(shape:DisplayNode, source:DisplayNode, fill:Bool):Void
	{
		if (!GraphicsAbi.copyStyles(shape, source, fill)) throw new haxe.Exception("Flight could not carry the shape styles forward.");
	}

	public static inline function applyMask(target:DisplayNode, mask:DisplayNode, scroll:flight.ClipRegion, detached:Bool):Bool
		return GraphicsAbi.applyMask(target, mask, scroll, detached);

	/** Starts a fill with a packed 0xRRGGBBAA color. **/
	public static inline function appendShapeBeginFill(shape:DisplayNode, color:Float):Void
		command(shape, "beginFill", [color]);

	public static inline function appendShapeEndFill(shape:DisplayNode):Void command(shape, "endFill", []);

	public static inline function appendShapeMoveTo(shape:DisplayNode, x:Float, y:Float):Void command(shape, "moveTo", [x, y]);

	public static inline function appendShapeLineTo(shape:DisplayNode, x:Float, y:Float):Void command(shape, "lineTo", [x, y]);

	public static inline function appendShapeQuadraticCurveTo(shape:DisplayNode, cx:Float, cy:Float, x:Float, y:Float):Void
		command(shape, "quadraticCurveTo", [cx, cy, x, y]);

	public static inline function appendShapeCubicCurveTo(shape:DisplayNode, cx:Float, cy:Float, dx:Float, dy:Float, x:Float, y:Float):Void
		command(shape, "cubicCurveTo", [cx, cy, dx, dy, x, y]);

	public static inline function appendShapeCircle(shape:DisplayNode, x:Float, y:Float, radius:Float):Void
		command(shape, "drawCircle", [x, y, radius]);

	public static inline function appendShapeEllipse(shape:DisplayNode, x:Float, y:Float, rx:Float, ry:Float):Void
		command(shape, "drawEllipse", [x, y, rx, ry]);

	public static inline function appendShapeRectangle(shape:DisplayNode, x:Float, y:Float, width:Float, height:Float):Void
		command(shape, "drawRectangle", [x, y, width, height]);

	public static inline function appendShapeRoundedRectangle(shape:DisplayNode, x:Float, y:Float, width:Float, height:Float, radius:Float):Void
		command(shape, "drawRoundedRectangle", [x, y, width, height, radius]);

	public static inline function appendShapeRoundedRectangleWithCornerRadii(shape:DisplayNode, x:Float, y:Float, width:Float, height:Float, tl:Float,
			tr:Float, br:Float, bl:Float):Void
		command(shape, "roundedCorners", [x, y, width, height, tl, tr, br, bl]);

	public static inline function appendShapeEllipticalArcTo(shape:DisplayNode, rx:Float, ry:Float, rotation:Float, large:Bool, sweep:Bool, x:Float,
			y:Float):Void
		command(shape, "ellipticalArcTo", [rx, ry, rotation, large, sweep, x, y]);

	public static inline function appendShapePath(shape:DisplayNode, commands:Array<Float>, data:Array<Float>, winding:GraphicsPathWinding):Void
		command(shape, "drawPath", [commands, data, (winding : String)]);

	public static inline function appendShapeDrawTriangles(shape:DisplayNode, vertices:Array<Float>, indices:Array<Float>, uvt:Array<Float>,
			culling:TriangleCulling, solid:Array<Float>):Void
	{
		final args:Array<Dynamic> = [vertices, indices, uvt, (culling : String)];
		if (solid != null) args.push(solid);
		command(shape, "drawTriangles", args);
	}

	/** A stroke of a packed 0xRRGGBBAA color, then the five line options, as Flight's `appendShapeLineStyle` writes it. **/
	public static inline function appendShapeLineStyle(shape:DisplayNode, thickness:Float, color:Float, hinting:Bool, scale:LineScaleMode, caps:CapsStyle,
			joints:JointStyle, miter:Float):Void
		command(shape, "lineStyle", [thickness, color, hinting, (scale : String), (caps : String), (joints : String), miter]);

	public static inline function appendShapeEndStroke(shape:DisplayNode):Void command(shape, "endStroke", []);

	/** Gradient stops are packed 0xRRGGBBAA colors. **/
	public static inline function appendShapeBeginGradientFill(shape:DisplayNode, type:GradientType, colors:Array<Float>, ratios:Array<Float>, matrix:Matrix,
			spread:SpreadMethod, interpolation:InterpolationMethod, focal:Float):Void
		command(shape, "beginGradientFill", [(type : String), colors, ratios, matrix, (spread : String), (interpolation : String), focal]);

	/** A gradient stroke carries its own thickness and line options, as Flight's `appendShapeLineGradientStyle` writes it. **/
	public static inline function appendShapeLineGradientStyle(shape:DisplayNode, thickness:Float, type:GradientType, colors:Array<Float>, ratios:Array<Float>,
			matrix:Matrix, spread:SpreadMethod, interpolation:InterpolationMethod, focal:Float, hinting:Bool, scale:LineScaleMode, caps:CapsStyle,
			joints:JointStyle, miter:Float):Void
		command(shape, "lineGradientStyle", [
			thickness, (type : String), colors, ratios, matrix, (spread : String), (interpolation : String), focal, hinting, (scale : String),
			(caps : String), (joints : String), miter
		]);

	public static inline function bitmapPaint(shape:DisplayNode, bitmap:flight.Bitmap, matrix:Matrix, repeat:Bool, smooth:Bool, line:Bool):Void
	{
		final arguments:Array<Dynamic> = [TEXTURE, matrix];
		if (line) arguments.push(null);
		command(shape, line ? "lineTextureStyle" : "beginTextureFill", arguments, bitmap, smooth, repeat);
	}

	public static inline function setBitmapStrokeOrigin(shape:DisplayNode, x:Float, y:Float):Void
		command(shape, "bitmapStrokeOrigin", [x, y]);

	public static function appendShapeShaderFill(shape:DisplayNode, color:Float, bitmap:BitmapData, repeat:Bool, smooth:Bool):Void
	{
		final pixels = bitmap != null && bitmap.readable ? @:privateAccess bitmap.__flightBitmap : null;
		final fallback:Dynamic = if (pixels != null) TEXTURE else if (bitmap != null && !bitmap.readable) true else null;
		// A clear color keeps Flight's own fill from drawing; the shader paints it, and the fallback serves the software path.
		command(shape, "beginFill", [Math.ffloor(color / 256.0) * 256.0, fallback], pixels, smooth, repeat);
	}

	// As command(shape, "drawPath", [SHADER_QUAD_COMMANDS, points, "evenOdd", atlasQuad]), written straight into the
	// buffer: HaxeFlixel draws one of these per sprite, every frame
	public static function appendShapeShaderQuad(shape:DisplayNode, points:Array<Float>, atlasQuad:Array<Float>):Void
	{
		final name = codes("drawPath");
		final winding = codes("evenOdd");
		final commands = SHADER_QUAD_COMMANDS;
		// The token count; tags for the name, the argument count and the four arguments; then their payloads
		final count = 13 + name.length + commands.length + points.length + winding.length + atlasQuad.length;
		final size = count * 8;
		if (buffer == null || buffer.length < size) buffer = Bytes.alloc(Std.int(Math.max(1024, size * 2)));
		final out = buffer;
		out.setDouble(0, 6);
		out.setDouble(8, 3);
		out.setDouble(16, 2);
		out.setDouble(24, 4);
		out.setDouble(32, 4);
		out.setDouble(40, 3);
		out.setDouble(48, 4);
		var offset = writeValues(out, 56, name);
		out.setDouble(offset, 4);
		offset += 8;
		offset = writeValues(out, offset, commands);
		offset = writeValues(out, offset, points);
		offset = writeValues(out, offset, winding);
		writeValues(out, offset, atlasQuad);
		final data:CommandBytes = #if hl out.getData() #else cpp.Pointer.arrayElem(out.getData(), 0).ptr #end;
		if (!GraphicsAbi.command(shape, data, size, null, false, false)) throw new haxe.Exception('Flight could not append the drawing command drawPath.');
	}

	private static inline function writeValues(out:Bytes, offset:Int, values:Array<Float>):Int
	{
		out.setDouble(offset, values.length);
		offset += 8;
		for (value in values)
		{
			out.setDouble(offset, value);
			offset += 8;
		}
		return offset;
	}

	// A command name's or enum string's code points, made once per string
	private static function codes(text:String):Array<Float>
	{
		var list = codeCache.get(text);
		if (list == null)
		{
			list = [for (code in new haxe.iterators.StringIteratorUnicode(text)) code];
			codeCache.set(text, list);
		}
		return list;
	}

	// Shape command tokens in Flight's flat command buffer format (`read_shape_command_buffer`): the token count,
	// one tag per token, then each token's payload in order. Command names and enum strings travel as code points.
	// Made on first use: another class's static initializer can draw before this class's statics are set, as
	// Flixel's FlxSpriteUtil does when it makes its drawing Sprite.
	private static var TEXTURE(get, never):TextureToken;
	private static var SHADER_QUAD_COMMANDS(get, never):Array<Float>;
	private static var tags(get, never):Array<Int>;
	private static var payload(get, never):Array<Float>;
	private static var texture:TextureToken;
	private static var shaderQuadCommands:Array<Float>;
	private static var tagList:Array<Int>;
	private static var payloadList:Array<Float>;
	private static var buffer:Bytes;
	private static var codeCacheMap:Map<String, Array<Float>>;
	private static var codeCache(get, never):Map<String, Array<Float>>;

	private static function get_codeCache():Map<String, Array<Float>> return codeCacheMap ?? (codeCacheMap = new Map());

	private static function get_TEXTURE():TextureToken return texture ?? (texture = new TextureToken());
	private static function get_SHADER_QUAD_COMMANDS():Array<Float> return shaderQuadCommands ?? (shaderQuadCommands = [1, 2, 2, 2, 2]);
	private static function get_tags():Array<Int> return tagList ?? (tagList = []);
	private static function get_payload():Array<Float> return payloadList ?? (payloadList = []);

	private static function command(shape:DisplayNode, name:String, arguments:Array<Dynamic>, bitmap:flight.Bitmap = null, smooth:Bool = false,
			repeat:Bool = false):Void
	{
		tags.resize(0);
		payload.resize(0);
		final nameCodes = codes(name);
		tags.push(3);
		payload.push(nameCodes.length);
		for (code in nameCodes) payload.push(code);
		encode(arguments.length);
		for (argument in arguments) encode(argument);
		final size = (1 + tags.length + payload.length) * 8;
		if (buffer == null || buffer.length < size) buffer = Bytes.alloc(Std.int(Math.max(1024, size * 2)));
		buffer.setDouble(0, tags.length);
		var offset = 8;
		for (tag in tags) { buffer.setDouble(offset, tag); offset += 8; }
		for (value in payload) { buffer.setDouble(offset, value); offset += 8; }
		final data:CommandBytes = #if hl buffer.getData() #else cpp.Pointer.arrayElem(buffer.getData(), 0).ptr #end;
		if (!GraphicsAbi.command(shape, data, size, cast bitmap, smooth, repeat)) throw new haxe.Exception('Flight could not append the drawing command $name.');
	}

	private static function encode(value:Dynamic):Void
	{
		if (value == null) tags.push(0);
		else if (value is Bool)
		{
			tags.push(1);
			payload.push(value ? 1 : 0);
		}
		else if (value is Float)
		{
			tags.push(2);
			payload.push(value);
		}
		else if (value is String)
		{
			tags.push(3);
			final text:String = value;
			final start = payload.length;
			payload.push(0);
			for (code in new haxe.iterators.StringIteratorUnicode(text)) payload.push(code);
			payload[start] = payload.length - start - 1;
		}
		else if (value is Matrix)
		{
			final matrix:Matrix = value;
			tags.push(5);
			payload.push(matrix.a);
			payload.push(matrix.b);
			payload.push(matrix.c);
			payload.push(matrix.d);
			payload.push(matrix.tx);
			payload.push(matrix.ty);
		}
		else if (value == TEXTURE)
		{
			// The texture made from the command's bitmap, the only entry in the texture list.
			tags.push(6);
			payload.push(0);
		}
		else
		{
			final values:Array<Float> = value;
			tags.push(4);
			payload.push(values.length);
			for (number in values) payload.push(number);
		}
	}
}

private class TextureToken
{
	public function new() {}
}

#if cpp
@:include("openfl_desktop_graphics.h")
#end
private extern class GraphicsAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_graphics_command") #else @:native("openfl_desktop_graphics_command") #end
	static function command(shape:DisplayNode, data:CommandBytes, size:Int, bitmap:BitmapPointer, smooth:Bool, repeat:Bool):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_graphics_copy") #else @:native("openfl_desktop_graphics_copy") #end
	static function copy(shape:DisplayNode, source:DisplayNode):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_graphics_map_scale9") #else @:native("openfl_desktop_graphics_map_scale9") #end
	static function mapScale9(shape:DisplayNode, source:DisplayNode, grid:flight.Rectangle, bounds:flight.Rectangle, scaleX:Float, scaleY:Float,
		strokeX:Float, strokeY:Float):Bool;

	#if openfl_flight_desktop_scale9_explain
	#if hl @:hlNative("flight", "openfl_desktop_graphics_explain_scale9") #else @:native("openfl_desktop_graphics_explain_scale9") #end
	static function explainScale9(source:DisplayNode, grid:flight.Rectangle, bounds:flight.Rectangle, scaleX:Float, scaleY:Float):Int;
	#end

	#if hl @:hlNative("flight", "openfl_desktop_graphics_copy_styles") #else @:native("openfl_desktop_graphics_copy_styles") #end
	static function copyStyles(shape:DisplayNode, source:DisplayNode, fill:Bool):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_graphics_apply_mask") #else @:native("openfl_desktop_graphics_apply_mask") #end
	static function applyMask(target:DisplayNode, mask:DisplayNode, scroll:flight.ClipRegion, detached:Bool):Bool;

	#if openfl_flight_desktop_graphics_raster
	#if hl @:hlNative("flight", "openfl_desktop_graphics_rasterize") #else @:native("openfl_desktop_graphics_rasterize") #end
	static function rasterize(shape:DisplayNode, pixels:CommandBytes, length:Int, width:Int, height:Int,
		a:Float, b:Float, c:Float, d:Float, tx:Float, ty:Float):Bool;
	#end
}
#end
