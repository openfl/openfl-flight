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
		#if ((hl || cpp) && openfl_flight_desktop_scale9_geometry && !openfl_flight_desktop_scale9_native)
		// Flight maps the geometry; the OpenFL paint rules run in Haxe over Flight's shape command tokens.
		final mapped = FlightDesktopScale9Paint.map(shape, source, nativeGrid, nativeBounds, scaleX, scaleY, strokeX, strokeY);
		#else
		final mapped = GraphicsAbi.mapScale9(shape, source, nativeGrid, nativeBounds, scaleX, scaleY, strokeX, strokeY);
		#end
		flight.Geometry.freeRectangle(nativeBounds);
		flight.Geometry.freeRectangle(nativeGrid);
		return mapped;
	}

	public static inline function copyActiveStyles(shape:DisplayNode, source:DisplayNode, fill:Bool):Void
	{
		if (!GraphicsAbi.copyStyles(shape, source, fill)) throw new haxe.Exception("Flight could not carry the shape styles forward.");
	}

	public static inline function applyMask(target:DisplayNode, mask:DisplayNode, scroll:flight.ClipRegion, detached:Bool):Bool
		return GraphicsAbi.applyMask(target, mask, scroll, detached);

	public static inline function appendShapeBeginFill(shape:DisplayNode, color:Float, alpha:Float):Void
		command(shape, "beginFill", [color, alpha]);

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

	public static inline function appendShapeLineStyle(shape:DisplayNode, thickness:Null<Float>, color:Float, alpha:Float, hinting:Bool, scale:LineScaleMode,
			caps:CapsStyle, joints:JointStyle, miter:Float):Void
	{
		final width:Dynamic = thickness == null || Math.isNaN(thickness) ? {nan: true} : thickness;
		command(shape, "lineStyle", [width, color, alpha, hinting, (scale : String), (caps : String), (joints : String), miter]);
	}

	public static inline function appendShapeBeginGradientFill(shape:DisplayNode, type:GradientType, colors:Array<Float>, alphas:Array<Float>, ratios:Array<Float>,
			matrix:Matrix, spread:SpreadMethod, interpolation:InterpolationMethod, focal:Float):Void
		command(shape, "beginGradientFill", [(type : String), colors, alphas, ratios, matrixToken(matrix), (spread : String), (interpolation : String), focal]);

	public static inline function appendShapeLineGradientStyle(shape:DisplayNode, type:GradientType, colors:Array<Float>, alphas:Array<Float>, ratios:Array<Float>,
			matrix:Matrix, spread:SpreadMethod, interpolation:InterpolationMethod, focal:Float):Void
		command(shape, "lineGradientStyle", [(type : String), colors, alphas, ratios, matrixToken(matrix), (spread : String), (interpolation : String), focal]);

	public static inline function bitmapPaint(shape:DisplayNode, bitmap:flight.Bitmap, matrix:Matrix, repeat:Bool, smooth:Bool, line:Bool):Void
	{
		final arguments:Array<Dynamic> = [{texture: true}, matrixToken(matrix)];
		if (line) arguments.push(null);
		command(shape, line ? "lineTextureStyle" : "beginTextureFill", arguments, bitmap, smooth, repeat);
	}

	public static inline function setBitmapStrokeOrigin(shape:DisplayNode, x:Float, y:Float):Void
		command(shape, "bitmapStrokeOrigin", [x, y]);

	public static function appendShapeShaderFill(shape:DisplayNode, color:Float, bitmap:BitmapData, repeat:Bool, smooth:Bool):Void
	{
		final pixels = bitmap != null && bitmap.readable ? @:privateAccess bitmap.__flightBitmap : null;
		final fallback:Dynamic = if (pixels != null) {texture: true} else if (bitmap != null && !bitmap.readable) true else null;
		command(shape, "beginFill", [color, 0, fallback], pixels, smooth, repeat);
	}

	public static function appendShapeShaderQuad(shape:DisplayNode, points:Array<Float>, atlasQuad:Array<Float>):Void
		command(shape, "drawPath", [[1, 2, 2, 2, 2], points, "evenOdd", atlasQuad]);

	private static inline function matrixToken(matrix:Matrix):Dynamic
		return matrix == null ? null : {matrix: [matrix.a, matrix.b, matrix.c, matrix.d, matrix.tx, matrix.ty]};

	private static function command(shape:DisplayNode, name:String, arguments:Array<Dynamic>, bitmap:flight.Bitmap = null, smooth:Bool = false,
			repeat:Bool = false):Void
	{
		final bytes = Bytes.ofString(haxe.Json.stringify([name, arguments, smooth, repeat]));
		final data:CommandBytes = #if hl bytes.getData() #else cpp.Pointer.arrayElem(bytes.getData(), 0).ptr #end;
		if (!GraphicsAbi.command(shape, data, bytes.length, cast bitmap)) throw new haxe.Exception('Flight could not append the drawing command $name.');
	}
}

#if cpp
@:include("openfl_desktop_graphics.h")
#end
private extern class GraphicsAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_graphics_command") #else @:native("openfl_desktop_graphics_command") #end
	static function command(shape:DisplayNode, data:CommandBytes, size:Int, bitmap:BitmapPointer):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_graphics_copy") #else @:native("openfl_desktop_graphics_copy") #end
	static function copy(shape:DisplayNode, source:DisplayNode):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_graphics_map_scale9") #else @:native("openfl_desktop_graphics_map_scale9") #end
	static function mapScale9(shape:DisplayNode, source:DisplayNode, grid:flight.Rectangle, bounds:flight.Rectangle, scaleX:Float, scaleY:Float,
		strokeX:Float, strokeY:Float):Bool;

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
