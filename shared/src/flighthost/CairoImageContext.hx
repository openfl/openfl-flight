package flighthost;

#if (hl || cpp)
import haxe.io.Bytes;

#if hl
private typedef CairoHandle = hl.Bytes;
private typedef PixelPointer = hl.Bytes;
#else
private typedef CairoHandle = cpp.Star<cpp.Void>;
private typedef PixelPointer = cpp.Star<cpp.UInt8>;
#end

/** Owns a Cairo image surface and its drawing context. **/
@:noCompletion
@:keep
class CairoImageContext
{
	public final width:Int;
	public final height:Int;
	public var lineWidth(get, set):Float;

	private var handle:CairoHandle;

	public function new(width:Int, height:Int)
	{
		this.width = width;
		this.height = height;
		handle = CairoAbi.create(width, height);
		if (handle == null) throw new haxe.Exception('Could not create a Cairo image surface of size ${width}x${height}.');
	}

	public function close():Void
	{
		if (handle == null) return;
		CairoAbi.close(handle);
		handle = null;
	}

	/** Copies the surface as tightly packed premultiplied RGBA. **/
	public function copyPixels(destination:Bytes):Void
	{
		if (!CairoAbi.copyPixels(requireHandle(), pixelPointer(destination), destination.length))
			throw new haxe.Exception("Could not read pixels from the Cairo image surface.");
	}

	/** Replaces tightly packed premultiplied RGBA pixels in the surface. **/
	public function replacePixels(source:Bytes):Void
	{
		if (!CairoAbi.replacePixels(requireHandle(), pixelPointer(source), source.length))
			throw new haxe.Exception("Could not write pixels to the Cairo image surface.");
	}

	public function paintImage(source:CairoImageContext, alpha:Float, smoothing:Bool):Void
	{
		CairoAbi.paintImage(requireHandle(), source.requireHandle(), alpha, smoothing);
	}

	private function pixelPointer(pixels:Bytes):PixelPointer
	{
		if (pixels == null || pixels.length != width * height * 4)
			throw new haxe.Exception("The Cairo pixel buffer must match the surface dimensions.");
		final data = pixels.getData();
		return #if hl data.bytes #else cpp.Pointer.arrayElem(data, 0).ptr #end;
	}

	public function setSourceRGB(red:Float, green:Float, blue:Float):Void
	{
		setSourceRGBA(red, green, blue, 1);
	}


	public function setMatrix(a:Float, b:Float, c:Float, d:Float, tx:Float, ty:Float):Void
	{
		CairoAbi.setMatrix(requireHandle(), a, b, c, d, tx, ty);
	}

	public function identityMatrix():Void
	{
		CairoAbi.identityMatrix(requireHandle());
	}

	public function translate(x:Float, y:Float):Void
	{
		CairoAbi.translate(requireHandle(), x, y);
	}

	public function scale(x:Float, y:Float):Void
	{
		CairoAbi.scale(requireHandle(), x, y);
	}

	public function save():Void
	{
		CairoAbi.save(requireHandle());
	}

	public function restore():Void
	{
		CairoAbi.restore(requireHandle());
	}

	public function newPath():Void
	{
		CairoAbi.newPath(requireHandle());
	}

	public function closePath():Void
	{
		CairoAbi.closePath(requireHandle());
	}

	public function moveTo(x:Float, y:Float):Void
	{
		CairoAbi.moveTo(requireHandle(), x, y);
	}

	public function lineTo(x:Float, y:Float):Void
	{
		CairoAbi.lineTo(requireHandle(), x, y);
	}

	public function quadraticTo(cx:Float, cy:Float, x:Float, y:Float):Void
	{
		CairoAbi.quadraticTo(requireHandle(), cx, cy, x, y);
	}

	public function curveTo(x1:Float, y1:Float, x2:Float, y2:Float, x3:Float, y3:Float):Void
	{
		CairoAbi.curveTo(requireHandle(), x1, y1, x2, y2, x3, y3);
	}

	public function arc(x:Float, y:Float, radius:Float, start:Float, end:Float):Void
	{
		CairoAbi.arc(requireHandle(), x, y, radius, start, end);
	}

	public function rectangle(x:Float, y:Float, width:Float, height:Float):Void
	{
		CairoAbi.rectangle(requireHandle(), x, y, width, height);
	}

	public function clip():Void
	{
		CairoAbi.clip(requireHandle());
	}

	public function resetClip():Void
	{
		CairoAbi.resetClip(requireHandle());
	}

	public function setSourceRGBA(red:Float, green:Float, blue:Float, alpha:Float):Void
	{
		CairoAbi.setSourceRGBA(requireHandle(), red, green, blue, alpha);
	}

	public function setOperator(value:Int):Int
	{
		CairoAbi.setOperator(requireHandle(), value);
		return value;
	}

	public function setAntialias(value:Int):Void
	{
		CairoAbi.setAntialias(requireHandle(), value);
	}

	private function get_lineWidth():Float
	{
		return CairoAbi.getLineWidth(requireHandle());
	}

	private function set_lineWidth(value:Float):Float
	{
		CairoAbi.setLineWidth(requireHandle(), value);
		return value;
	}

	public function fill():Void
	{
		CairoAbi.fill(requireHandle());
	}

	public function fillPreserve():Void
	{
		CairoAbi.fillPreserve(requireHandle());
	}

	public function stroke():Void
	{
		CairoAbi.stroke(requireHandle());
	}

	public function strokePreserve():Void
	{
		CairoAbi.strokePreserve(requireHandle());
	}

	public function paint():Void
	{
		CairoAbi.paint(requireHandle());
	}

	public function paintWithAlpha(alpha:Float):Void
	{
		CairoAbi.paintWithAlpha(requireHandle(), alpha);
	}

	private function requireHandle():CairoHandle
	{
		if (handle == null) throw new haxe.Exception("The Cairo image context is closed.");
		return handle;
	}
}

@:build(flighthost.NativeBindingBuild.link("native/cairo", "openfl_cairo"))
#if cpp
@:include("openfl_cairo.h")
#end
private extern class CairoAbi
{
	#if hl @:hlNative("openfl_cairo", "create") #else @:native("openfl_cairo_create") #end
	static function create(width:Int, height:Int):CairoHandle;

	#if hl @:hlNative("openfl_cairo", "close") #else @:native("openfl_cairo_close") #end
	static function close(context:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "copy_pixels") #else @:native("openfl_cairo_copy_pixels") #end
	static function copyPixels(context:CairoHandle, output:PixelPointer, length:Int):Bool;

	#if hl @:hlNative("openfl_cairo", "replace_pixels") #else @:native("openfl_cairo_replace_pixels") #end
	static function replacePixels(context:CairoHandle, pixels:PixelPointer, length:Int):Bool;

	#if hl @:hlNative("openfl_cairo", "paint_image") #else @:native("openfl_cairo_paint_image") #end
	static function paintImage(context:CairoHandle, image:CairoHandle, alpha:Float, smoothing:Bool):Void;

	#if hl @:hlNative("openfl_cairo", "set_matrix") #else @:native("openfl_cairo_set_matrix") #end
	static function setMatrix(context:CairoHandle, a:Float, b:Float, c:Float, d:Float, tx:Float, ty:Float):Void;

	#if hl @:hlNative("openfl_cairo", "identity_matrix") #else @:native("openfl_cairo_identity_matrix") #end
	static function identityMatrix(context:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "translate") #else @:native("openfl_cairo_translate") #end
	static function translate(context:CairoHandle, x:Float, y:Float):Void;

	#if hl @:hlNative("openfl_cairo", "scale") #else @:native("openfl_cairo_scale") #end
	static function scale(context:CairoHandle, x:Float, y:Float):Void;

	#if hl @:hlNative("openfl_cairo", "save") #else @:native("openfl_cairo_save") #end
	static function save(context:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "restore") #else @:native("openfl_cairo_restore") #end
	static function restore(context:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "new_path") #else @:native("openfl_cairo_new_path") #end
	static function newPath(context:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "close_path") #else @:native("openfl_cairo_close_path") #end
	static function closePath(context:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "move_to") #else @:native("openfl_cairo_move_to") #end
	static function moveTo(context:CairoHandle, x:Float, y:Float):Void;

	#if hl @:hlNative("openfl_cairo", "line_to") #else @:native("openfl_cairo_line_to") #end
	static function lineTo(context:CairoHandle, x:Float, y:Float):Void;

	#if hl @:hlNative("openfl_cairo", "quadratic_to") #else @:native("openfl_cairo_quadratic_to") #end
	static function quadraticTo(context:CairoHandle, cx:Float, cy:Float, x:Float, y:Float):Void;

	#if hl @:hlNative("openfl_cairo", "curve_to") #else @:native("openfl_cairo_curve_to") #end
	static function curveTo(context:CairoHandle, x1:Float, y1:Float, x2:Float, y2:Float, x3:Float, y3:Float):Void;

	#if hl @:hlNative("openfl_cairo", "arc") #else @:native("openfl_cairo_arc") #end
	static function arc(context:CairoHandle, x:Float, y:Float, radius:Float, start:Float, end:Float):Void;

	#if hl @:hlNative("openfl_cairo", "rectangle") #else @:native("openfl_cairo_rectangle") #end
	static function rectangle(context:CairoHandle, x:Float, y:Float, width:Float, height:Float):Void;

	#if hl @:hlNative("openfl_cairo", "clip") #else @:native("openfl_cairo_clip") #end
	static function clip(context:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "reset_clip") #else @:native("openfl_cairo_reset_clip") #end
	static function resetClip(context:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "set_source") #else @:native("openfl_cairo_set_source") #end
	static function setSourceRGBA(context:CairoHandle, red:Float, green:Float, blue:Float, alpha:Float):Void;

	#if hl @:hlNative("openfl_cairo", "set_operator") #else @:native("openfl_cairo_set_operator") #end
	static function setOperator(context:CairoHandle, value:Int):Void;

	#if hl @:hlNative("openfl_cairo", "set_antialias") #else @:native("openfl_cairo_set_antialias") #end
	static function setAntialias(context:CairoHandle, value:Int):Void;

	#if hl @:hlNative("openfl_cairo", "get_line_width") #else @:native("openfl_cairo_get_line_width") #end
	static function getLineWidth(context:CairoHandle):Float;

	#if hl @:hlNative("openfl_cairo", "set_line_width") #else @:native("openfl_cairo_set_line_width") #end
	static function setLineWidth(context:CairoHandle, value:Float):Void;

	#if hl @:hlNative("openfl_cairo", "fill") #else @:native("openfl_cairo_fill") #end
	static function fill(context:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "fill_preserve") #else @:native("openfl_cairo_fill_preserve") #end
	static function fillPreserve(context:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "stroke") #else @:native("openfl_cairo_stroke") #end
	static function stroke(context:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "stroke_preserve") #else @:native("openfl_cairo_stroke_preserve") #end
	static function strokePreserve(context:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "paint") #else @:native("openfl_cairo_paint") #end
	static function paint(context:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "paint_with_alpha") #else @:native("openfl_cairo_paint_with_alpha") #end
	static function paintWithAlpha(context:CairoHandle, alpha:Float):Void;
}
#end
