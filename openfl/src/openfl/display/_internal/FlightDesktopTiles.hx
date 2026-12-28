package openfl.display._internal;

#if openfl_flight_native_host
import flight.FlightNode;
import flight.GlRenderState;
import flight.WgpuRenderState;
import flight.WinitHostRenderTarget;
import haxe.io.Bytes;
import openfl.display._internal.BitmapStorage.BitmapHandle;
import openfl.geom.Matrix;

/** Adds OpenFL's tile rendering features to the pinned desktop package. **/
@:noCompletion
class FlightDesktopTiles
{
	// Registered sources by their inputs: HaxeFlixel gives every graphic its own FlxShader with the same GLSL, and each
	// registration translates and stores the sources again (the native registry never frees one), so equal inputs share an id
	static final registeredSources = new Map<String, Int>();

	/**
		Registers a shader's desktop sources natively and returns their id for `setShader`, or 0 if they could not be
		registered. Each shader does this once per source, so a draw sends only its own values.
	**/
	public static function encodeShaderSources(source:String, vertex:String, tile:Bool, uniformNames:Array<String>, samplers:Array<String>):Int
	{
		// No NUL separators: HashLink's string map hashes and compares a key only up to its first NUL
		final key = (tile ? "t" : "p") + uniformNames.length + "\x1f" + uniformNames.join("\x1f") + "\x01" + samplers.join("\x1f") + "\x01"
			+ (vertex == null ? "\x02" : vertex) + "\x01" + source;
		final registered = registeredSources.get(key);
		if (registered != null) return registered;
		final id = registerShaderSources(source, vertex, tile, uniformNames, samplers);
		if (id != 0) registeredSources.set(key, id);
		return id;
	}

	static function registerShaderSources(source:String, vertex:String, tile:Bool, uniformNames:Array<String>, samplers:Array<String>):Int
	{
		final desktopVertex = vertex == null ? FlightWebShaderSource.paintVertex : FlightWebShaderSource.displayVertex(vertex, tile);
		final desktopFragment = vertex != null ? FlightWebShaderSource.displayFragment(source, tile)
			: tile ? FlightWebShaderSource.tileFragment(source) : FlightWebShaderSource.paintFragment(source);
		final atlasVertex = tile ? null : FlightWebShaderSource.quadVertex(desktopVertex);
		final triangleVertex = tile ? null : FlightWebShaderSource.triangleVertex(desktopVertex);
		final payload = Bytes.ofString(haxe.Json.stringify({
			vertex: desktopVertex,
			fragment: desktopFragment,
			atlasVertex: atlasVertex,
			triangleVertex: triangleVertex,
			wgpu: FlightWgpuShaderSource.display(desktopVertex, desktopFragment),
			wgpuAtlas: atlasVertex == null ? null : FlightWgpuShaderSource.display(atlasVertex, desktopFragment),
			wgpuTriangles: triangleVertex == null ? null : FlightWgpuShaderSource.display(triangleVertex, desktopFragment),
			uniformNames: uniformNames,
			samplers: samplers
		}));
		final data = #if hl payload.getData().bytes #else cpp.Pointer.ofArray(payload.getData()).raw #end;
		return TileAbi.shaderSources(data, payload.length);
	}

	/** Sets the node's shader from sources registered by `encodeShaderSources` and this draw's values, or removes it (null or 0) **/
	public static function setShader(node:FlightNode, sources:Null<Int>, uniforms:Dynamic, ?samplers:Array<String>, ?paintInverse:Matrix):Void
	{
		if (sources == null || sources == 0)
		{
			TileAbi.shader(node, 0, null, 0);
			return;
		}
		final payload = Bytes.ofString(haxe.Json.stringify({
			uniforms: uniforms,
			samplers: samplers,
			inverse: paintInverse == null ? null : [paintInverse.a, paintInverse.b, paintInverse.c, paintInverse.d, paintInverse.tx, paintInverse.ty]
		}));
		final data = #if hl payload.getData().bytes #else cpp.Pointer.ofArray(payload.getData()).raw #end;
		TileAbi.shader(node, sources, data, payload.length);
	}

	/**
		Sets the node's shader from sources registered by `encodeShaderSources` and this draw's values: `count` numbers in
		`values`, 1 and the paint inverse matrix or 0 for a tile, then each registered uniform's value count and values.
	**/
	public static inline function setShaderValues(node:FlightNode, sources:Int, values:Bytes, count:Int):Void
		TileAbi.shaderValues(node, sources, #if hl values.getData().bytes #else (cpp.Pointer.ofArray(values.getData()).reinterpret() : cpp.Pointer<Float>).raw #end, count);

	public static inline function setShaderInput(node:FlightNode, index:Int, bitmap:BitmapHandle, linear:Bool):Void
		TileAbi.shaderInput(node, index, bitmap, linear);

	public static inline function copyShapeShader(source:FlightNode, target:FlightNode):Void TileAbi.copyShapeShader(source, target);

	public static inline function install(state:GlRenderState):Void TileAbi.install(state);

	public static function installWgpu(state:WgpuRenderState):Void
	{
		if (!TileAbi.installWgpu(state)) throw new haxe.Exception("Could not install Winit's display shader renderer.");
	}

	public static inline function enableCapture(target:WinitHostRenderTarget):Bool return TileAbi.enableCapture(target);

	public static inline function capture(target:WinitHostRenderTarget):flight.Bitmap return TileAbi.capture(target);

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
	#if hl @:hlNative("flight", "openfl_desktop_tile_shader_sources") #else @:native("openfl_desktop_tile_shader_sources") #end
	static function shaderSources(data:#if hl hl.Bytes #else cpp.RawPointer<cpp.UInt8> #end, length:Int):Int;

	#if hl @:hlNative("flight", "openfl_desktop_tile_shader_values") #else @:native("openfl_desktop_tile_shader_values") #end
	static function shaderValues(node:FlightNode, sources:Int, data:#if hl hl.Bytes #else cpp.RawPointer<Float> #end, count:Int):Void;

	#if hl @:hlNative("flight", "openfl_desktop_tile_shader") #else @:native("openfl_desktop_tile_shader") #end
	static function shader(node:FlightNode, sources:Int, data:#if hl hl.Bytes #else cpp.RawPointer<cpp.UInt8> #end, length:Int):Void;

	#if hl @:hlNative("flight", "openfl_desktop_tile_shader_input") #else @:native("openfl_desktop_tile_shader_input") #end
	static function shaderInput(node:FlightNode, index:Int, bitmap:BitmapHandle, linear:Bool):Void;

	#if hl @:hlNative("flight", "openfl_desktop_copy_shape_shader") #else @:native("openfl_desktop_copy_shape_shader") #end
	static function copyShapeShader(source:FlightNode, target:FlightNode):Void;

	#if hl @:hlNative("flight", "openfl_desktop_tiles_install_gl") #else @:native("openfl_desktop_tiles_install_gl") #end
	static function install(state:GlRenderState):Void;

	#if hl @:hlNative("flight", "openfl_desktop_tiles_install_wgpu") #else @:native("openfl_desktop_tiles_install_wgpu") #end
	static function installWgpu(state:WgpuRenderState):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_tile_enable_capture") #else @:native("openfl_desktop_tile_enable_capture") #end
	static function enableCapture(target:WinitHostRenderTarget):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_tile_capture") #else @:native("openfl_desktop_tile_capture") #end
	static function capture(target:WinitHostRenderTarget):flight.Bitmap;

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
