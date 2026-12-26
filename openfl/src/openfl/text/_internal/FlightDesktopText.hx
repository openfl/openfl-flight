package openfl.text._internal;

#if openfl_flight_desktop_text
import flight.FlightNode;
import flight.TextHost;
import flight.TextLayoutResult;
import haxe.Json;
import haxe.io.Bytes;
import lime._internal.flight.FlightDesktopKeyboardInput.FlightDesktopKey;
import openfl.text.Font;
#if openfl_flight_desktop_font_vertical_metrics
import openfl.text.TextLineMetrics;
#end

#if hl
private typedef BytePointer = hl.Bytes;
#else
private typedef BytePointer = cpp.Star<cpp.UInt8>;
#end

@:unreflective
private class DesktopTextLayoutHandle
{
	public var value:TextLayoutResult;
	public function new() {}
}

/** Keeps the native pointer out of hxcpp's dynamic callback arguments. **/
@:noCompletion
abstract DesktopTextLayout(DesktopTextLayoutHandle)
{
	public inline function new(value:TextLayoutResult)
	{
		this = new DesktopTextLayoutHandle();
		this.value = value;
	}
	@:to public inline function toNative():TextLayoutResult return this.value;
}

@:access(openfl.text.Font)
@:access(openfl.display._internal.FlightDesktopHost)
@:noCompletion
class FlightDesktopText
{
	public static function create():FlightNode
	{
		final node = DesktopTextAbi.create(Font.__getTextHost());
		if (node == null) throw new haxe.Exception("Flight could not allocate desktop RichText.");
		return node;
	}

	#if openfl_flight_desktop_text_canvas
	public static function installGl(state:flight.GlRenderState):Void
	{
		if (!DesktopTextCanvasAbi.installGl(state, Font.__getTextHost())) throw new haxe.Exception("Could not install the SDL text canvas.");
	}

	public static function installWgpu(state:flight.WgpuRenderState):Void
	{
		if (!DesktopTextCanvasAbi.installWgpu(state, Font.__getTextHost())) throw new haxe.Exception("Could not install the Winit text canvas.");
	}
	#if openfl_flight_desktop_text_raster
	public static function rasterize(node:FlightNode, pixels:Bytes, width:Int, height:Int, pixelRatio:Float, monochrome:Bool):Bool
	{
		#if openfl_flight_desktop_text_raster_monochrome
		if (monochrome)
			return DesktopTextCanvasAbi.rasterizeMonochrome(node, Font.__getTextHost(), pointer(pixels), pixels.length, width, height, pixelRatio);
		#end
		return DesktopTextCanvasAbi.rasterize(node, Font.__getTextHost(), pointer(pixels), pixels.length, width, height, pixelRatio);
	}
	#end
	#end

	public static function setFormats(node:FlightNode, base:Dynamic, ranges:Array<Array<Dynamic>>):Void
		setEncodedFormats(node, encodeFormats(base, ranges));

	public static function encodeFormats(base:Dynamic, ranges:Array<Array<Dynamic>>):String
		return Json.stringify({base: base, ranges: ranges});

	public static function setEncodedFormats(node:FlightNode, formats:String):Void
	{
		final bytes = Bytes.ofString(formats);
		if (!DesktopTextAbi.formats(node, pointer(bytes), bytes.length)) throw new haxe.Exception("Flight could not set text formats.");
	}

	public static function setOptions(node:FlightNode, displayAsPassword:Bool, passwordCharacter:String, restrict:String):Void
	{
		final bytes = Bytes.ofString(Json.stringify({displayAsPassword: displayAsPassword, passwordCharacter: passwordCharacter, restrict: restrict}));
		if (!DesktopTextAbi.options(node, pointer(bytes), bytes.length)) throw new haxe.Exception("Flight could not set text input options.");
	}

	public static function write(node:FlightNode, value:String):Void
	{
		final bytes = Bytes.ofString(value);
		if (!DesktopTextAbi.setString(node, pointer(bytes), bytes.length)) throw new haxe.Exception("Flight could not set text.");
	}

	public static function read(node:FlightNode):String
	{
		final length = DesktopTextAbi.getString(node, null, 0);
		if (length == 0) return "";
		final bytes = Bytes.alloc(length);
		DesktopTextAbi.getString(node, pointer(bytes), length);
		return bytes.toString();
	}

	public static function insert(node:FlightNode, value:String):Void
	{
		final bytes = Bytes.ofString(value);
		DesktopTextAbi.insert(node, pointer(bytes), bytes.length);
	}

	public static function filter(node:FlightNode, value:String, replacing:Int):String
	{
		final input = Bytes.ofString(value);
		final output = Bytes.alloc(input.length);
		var length = DesktopTextAbi.filter(node, pointer(input), input.length, replacing, pointer(output), output.length);
		if (length <= output.length) return output.getString(0, length);
		final expanded = Bytes.alloc(length);
		length = DesktopTextAbi.filter(node, pointer(input), input.length, replacing, pointer(expanded), expanded.length);
		return expanded.getString(0, length);
	}

	public static function key(node:FlightNode, event:FlightDesktopKey):Bool
	{
		final bytes = Bytes.ofString(Json.stringify(event));
		return DesktopTextAbi.key(node, pointer(bytes), bytes.length);
	}

	public static inline function focus(node:FlightNode, focused:Bool):Void DesktopTextAbi.focus(node, focused);

	public static function setCaretColor(node:FlightNode, color:Int):Void
	{
		final state = DesktopTextAbi.inputState(node);
		if (state == null) return;
		state.caretColor = color;
		flight.Text.freeTextInputStateRef(state);
		flight.Node.invalidateNodeAppearance(node);
	}

	public static inline function lineHeight(layout:TextLayoutResult, index:Int):Float return DesktopTextAbi.lineHeight(layout, index);
	public static inline function scroll(node:FlightNode, vertical:Bool):Int return Std.int(DesktopTextAbi.scroll(node, vertical));

	#if openfl_flight_desktop_font_vertical_metrics
	public static function emptyLineMetrics(format:Dynamic, x:Float):TextLineMetrics
	{
		final shaper = flight.HostText.getTextHostShaperCapabilities(Font.__getTextHost());
		if (shaper == null) return null;
		final native = DesktopTextAbi.createFormat();
		if (native == null) return null;
		native.font = format.font;
		native.bold = format.bold;
		native.italic = format.italic;
		final metrics = flight.Textshaper.getFontMetrics(shaper, native);
		flight.Text.freeTextFormatRef(native);
		if (metrics == null) return null;
		final units = metrics.unitsPerEm;
		final scale = units > 0 ? (format.size ?? 12) / units : 0;
		final ascent = metrics.ascent * scale;
		final descent = metrics.descent * scale;
		flight.Textshaper.freeFontMetrics(metrics);
		if (units <= 0) return null;
		final leading = format.leading ?? 0;
		return new TextLineMetrics(x, 0, Math.ceil(ascent + descent + leading), ascent, descent, leading);
	}
	#end

	public static function withLayout<T>(node:FlightNode, read:DesktopTextLayout->T):T
	{
		final layout = DesktopTextAbi.layout(node);
		try
		{
			final result = read(new DesktopTextLayout(layout));
			flight.Textlayout.freeTextLayoutResultRef(layout);
			return result;
		}
		catch (error:Dynamic)
		{
			flight.Textlayout.freeTextLayoutResultRef(layout);
			throw error;
		}
	}

	private static inline function pointer(bytes:Bytes):BytePointer
	{
		return #if hl bytes.getData() #else (bytes.length == 0 ? null : cpp.Pointer.arrayElem(bytes.getData(), 0).ptr) #end;
	}
}

#if cpp
@:include("openfl_desktop_text.h")
#end
private extern class DesktopTextAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_text_create") #else @:native("openfl_desktop_text_create") #end
	static function create(host:TextHost):FlightNode;

	#if openfl_flight_desktop_font_vertical_metrics
	#if hl @:hlNative("flight", "flight_create_text_format") #else @:native("flight_create_text_format") #end
	static function createFormat():flight.TextFormat;
	#end

	#if hl @:hlNative("flight", "openfl_desktop_text_formats") #else @:native("openfl_desktop_text_formats") #end
	static function formats(node:FlightNode, bytes:BytePointer, length:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_text_options") #else @:native("openfl_desktop_text_options") #end
	static function options(node:FlightNode, bytes:BytePointer, length:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_text_focus") #else @:native("openfl_desktop_text_focus") #end
	static function focus(node:FlightNode, focused:Bool):Void;

	#if hl @:hlNative("flight", "flight_get_text_input_state") #else @:native("flight_get_text_input_state") #end
	static function inputState(node:FlightNode):flight.TextInputState;

	#if hl @:hlNative("flight", "openfl_desktop_text_key") #else @:native("openfl_desktop_text_key") #end
	static function key(node:FlightNode, bytes:BytePointer, length:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_text_line_height") #else @:native("openfl_desktop_text_line_height") #end
	static function lineHeight(layout:TextLayoutResult, index:Int):Float;

	#if hl @:hlNative("flight", "openfl_desktop_text_set_string") #else @:native("openfl_desktop_text_set_string") #end
	static function setString(node:FlightNode, bytes:BytePointer, length:Int):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_text_insert") #else @:native("openfl_desktop_text_insert") #end
	static function insert(node:FlightNode, bytes:BytePointer, length:Int):Void;

	#if hl @:hlNative("flight", "openfl_desktop_text_string") #else @:native("openfl_desktop_text_string") #end
	static function getString(node:FlightNode, bytes:BytePointer, capacity:Int):Int;

	#if hl @:hlNative("flight", "openfl_desktop_text_restrict") #else @:native("openfl_desktop_text_restrict") #end
	static function filter(node:FlightNode, input:BytePointer, length:Int, replacing:Int, output:BytePointer, capacity:Int):Int;

	#if hl @:hlNative("flight", "openfl_desktop_text_scroll") #else @:native("openfl_desktop_text_scroll") #end
	static function scroll(node:FlightNode, vertical:Bool):Float;

	#if hl @:hlNative("flight", "openfl_desktop_text_layout") #else @:native("openfl_desktop_text_layout") #end
	static function layout(node:FlightNode):TextLayoutResult;
}

#if openfl_flight_desktop_text_canvas
#if cpp
@:include("openfl_desktop_text_canvas.h")
#end
private extern class DesktopTextCanvasAbi
{
	#if hl @:hlNative("flight", "openfl_desktop_text_canvas_install_gl") #else @:native("openfl_desktop_text_canvas_install_gl") #end
	static function installGl(state:flight.GlRenderState, host:TextHost):Bool;

	#if hl @:hlNative("flight", "openfl_desktop_text_canvas_install_wgpu") #else @:native("openfl_desktop_text_canvas_install_wgpu") #end
	static function installWgpu(state:flight.WgpuRenderState, host:TextHost):Bool;

	#if openfl_flight_desktop_text_raster
	#if hl @:hlNative("flight", "openfl_desktop_text_canvas_rasterize") #else @:native("openfl_desktop_text_canvas_rasterize") #end
	static function rasterize(node:FlightNode, host:TextHost, pixels:BytePointer, length:Int, width:Int, height:Int, pixelRatio:Float):Bool;
	#if openfl_flight_desktop_text_raster_monochrome
	#if hl @:hlNative("flight", "openfl_desktop_text_canvas_rasterize_monochrome") #else @:native("openfl_desktop_text_canvas_rasterize_monochrome") #end
	static function rasterizeMonochrome(node:FlightNode, host:TextHost, pixels:BytePointer, length:Int, width:Int, height:Int, pixelRatio:Float):Bool;
	#end
	#end
}
#end
#end
