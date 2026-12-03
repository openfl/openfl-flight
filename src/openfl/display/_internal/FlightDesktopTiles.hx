package openfl.display._internal;

#if openfl_flight_desktop_tiles
import flight.FlightNode;
import flight.SdlHostGlRenderState;
import haxe.io.Bytes;

/** Adds OpenFL's tile-specific GL behavior to the pinned desktop package. **/
@:noCompletion
class FlightDesktopTiles
{
	public static function setShader(node:FlightNode, source:String, uniforms:Dynamic):Void
	{
		if (source == null)
		{
			TileAbi.shader(node, null, 0);
			return;
		}
		final payload = Bytes.ofString(haxe.Json.stringify({
			vertex: FlightWebShaderSource.paintVertex,
			fragment: FlightWebShaderSource.tileFragment(source),
			uniforms: uniforms
		}));
		final data = #if hl payload.getData().bytes #else cpp.Pointer.ofArray(payload.getData()).raw #end;
		TileAbi.shader(node, data, payload.length);
	}

	public static inline function install(state:SdlHostGlRenderState):Void TileAbi.install(state);

	public static inline function subtract(node:FlightNode):Void TileAbi.subtract(node);

	public static inline function color(node:FlightNode, present:Bool, red:Single, green:Single, blue:Single, alpha:Single,
			redOffset:Single, greenOffset:Single, blueOffset:Single, alphaOffset:Single):Void
	{
		#if hl
		// Carry all eight floats together so HashLink does not pass them in separate argument registers.
		final channels = new hl.Bytes(32);
		channels.setF32(0, red);
		channels.setF32(4, green);
		channels.setF32(8, blue);
		channels.setF32(12, alpha);
		channels.setF32(16, redOffset);
		channels.setF32(20, greenOffset);
		channels.setF32(24, blueOffset);
		channels.setF32(28, alphaOffset);
		TileAbi.color(node, present, channels);
		#else
		TileAbi.color(node, present, red, green, blue, alpha, redOffset, greenOffset, blueOffset, alphaOffset);
		#end
	}
}

#if cpp
@:include("openfl_desktop_tiles.h")
#end
private extern class TileAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_tile_shader") #else @:native("openfl_desktop_tile_shader") #end
	static function shader(node:FlightNode, data:#if hl hl.Bytes #else cpp.RawPointer<cpp.UInt8> #end, length:Int):Void;

	#if hl @:hlNative("flight", "openfl_desktop_tiles_install_gl") #else @:native("openfl_desktop_tiles_install_gl") #end
	static function install(state:SdlHostGlRenderState):Void;

	#if hl @:hlNative("flight", "openfl_desktop_tile_subtract") #else @:native("openfl_desktop_tile_subtract") #end
	static function subtract(node:FlightNode):Void;

	#if hl
	@:hlNative("flight", "openfl_desktop_tile_color")
	static function color(node:FlightNode, present:Bool, channels:hl.Bytes):Void;
	#else
	@:native("openfl_desktop_tile_color")
	static function color(node:FlightNode, present:Bool, red:Single, green:Single, blue:Single, alpha:Single,
		redOffset:Single, greenOffset:Single, blueOffset:Single, alphaOffset:Single):Void;
	#end
}
#end
