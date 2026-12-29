package lime._internal.flight;

#if (hl || cpp)
import haxe.io.Bytes;

#if hl
private typedef CairoHandle = hl.Bytes;
private typedef PixelPointer = hl.Bytes;
private typedef HbFontPointer = hl.Abstract<"openfl_harfbuzz_font">;
private typedef FtFontPointer = hl.Abstract<"openfl_ft_font">;
private typedef HbBytePointer = hl.Bytes;
#else
private typedef CairoHandle = cpp.Star<cpp.Void>;
private typedef PixelPointer = cpp.Star<cpp.UInt8>;
private typedef HbFontPointer = cpp.Star<cpp.Void>;
private typedef FtFontPointer = cpp.Star<cpp.Void>;
private typedef HbBytePointer = cpp.RawPointer<cpp.UInt8>;
#end

/** The memory of an ARGB32 image surface: premultiplied, native-endian 32-bit words, `surfaceStride()` bytes a row. **/
typedef CairoSurfacePixels = #if hl hl.Bytes #else cpp.Star<cpp.UInt8> #end;

/** Owns a Cairo image surface and its drawing context. **/
@:noCompletion
@:keep
class CairoImageContext
{
	public final width:Int;
	public final height:Int;
	public var lineWidth(get, set):Float;

	/**
		Exchanges pixels with another owner of the same image, such as a
		bitmap that keeps its own copy. It runs after this surface flushes
		and before Cairo reads it as a source or starts drawing into it.
	**/
	public var synchronize:Null<Void->Void>;

	private var handle:CairoHandle;
	private final backing:Bytes;
	private var sourceBacking:Bytes;
	private final savedSources:Array<Bytes> = [];
	private var groupDepths:Array<Int>;

	public function new(width:Int, height:Int, ?pixels:Bytes, format:Int = 0, offset:Int = 0, stride:Int = 0, ?surface:CairoImageContext,
			groupTarget:Bool = false)
	{
		backing = groupTarget ? null : surface == null ? pixels : surface.backing;
		if (surface != null)
		{
			final source = surface.requireHandle();
			handle = groupTarget ? CairoAbi.contextForGroupTarget(source) : CairoAbi.contextForSurface(source);
		}
		else if (pixels != null && pixels.length > 0)
		{
			handle = CairoAbi.createForData(rawBytes(pixels), offset, pixels.length, format, width, height, stride);
		}
		else if (pixels == null)
		{
			handle = CairoAbi.create(width, height);
		}
		if (handle == null) throw new haxe.Exception('Could not create a Cairo image surface of size ${width}x${height}.');
		// Cairo's own size: a surface in error, which Cairo gives for a size or format it refuses, has none
		this.width = groupTarget || pixels != null ? CairoAbi.surfaceWidth(handle) : width;
		this.height = groupTarget || pixels != null ? CairoAbi.surfaceHeight(handle) : height;
		#if cpp
		cpp.vm.Gc.setFinalizer(this, cpp.Callable.fromStaticFunction(finalize));
		#end
	}

	#if cpp
	private static function finalize(context:CairoImageContext):Void context.close();
	#end

	public function close():Void
	{
		if (handle == null) return;
		CairoAbi.close(handle);
		handle = null;
		sourceBacking = null;
		savedSources.resize(0);
		groupDepths = null;
	}

	public static function strideForWidth(format:Int, width:Int):Int return CairoAbi.strideForWidth(format, width);
	public function forDrawing():CairoImageContext
	{
		synchronizeShared();
		return new CairoImageContext(width, height, null, 0, 0, 0, this);
	}

	public function forGroupTarget():CairoImageContext return new CairoImageContext(width, height, null, 0, 0, 0, this, true);
	public function surfaceFormat():Int return CairoAbi.surfaceFormat(requireHandle());
	public function surfaceStride():Int return CairoAbi.surfaceStride(requireHandle());

	/**
		The surface's own memory, flushed, so its pixels can be read or written in place; null for a surface that is not
		ARGB32 or is in error. After writing to it, call `markDirty()` before drawing again.
	**/
	public function surfaceData():Null<CairoSurfacePixels> return CairoAbi.surfaceData(requireHandle());

	public function markDirty():Void CairoAbi.markDirty(requireHandle());
	public function flush():Void
	{
		CairoAbi.flush(requireHandle());
		synchronizeShared();
	}

	private inline function synchronizeShared():Void
	{
		if (synchronize != null) synchronize();
	}

	public function status():Int return CairoAbi.status(requireHandle());
	public function getOperator():Int return CairoAbi.getOperator(requireHandle());
	public function getAntialias():Int return CairoAbi.getAntialias(requireHandle());
	public function getFillRule():Int return CairoAbi.getFillRule(requireHandle());
	public function setFillRule(value:Int):Void CairoAbi.setFillRule(requireHandle(), value);
	public function getLineCap():Int return CairoAbi.getLineCap(requireHandle());
	public function setLineCap(value:Int):Void CairoAbi.setLineCap(requireHandle(), value);
	public function getLineJoin():Int return CairoAbi.getLineJoin(requireHandle());
	public function setLineJoin(value:Int):Void CairoAbi.setLineJoin(requireHandle(), value);
	public function hasCurrentPoint():Bool return CairoAbi.hasCurrentPoint(requireHandle());

	public static function version():Int return CairoAbi.version();

	public static function versionString():String
	{
		final bytes = Bytes.alloc(64);
		final length = CairoAbi.versionString(rawBytes(bytes), bytes.length);
		return bytes.getString(0, length);
	}

	public function getFontFace():NativeCairoFontFace return @:privateAccess NativeCairoFontFace.wrap(CairoAbi.getFontFace(requireHandle()));
	public function setFontFace(face:NativeCairoFontFace):Void
		CairoAbi.setFontFace(requireHandle(), face == null ? null : @:privateAccess face.handle);
	public function setFontSize(size:Float):Void CairoAbi.setFontSize(requireHandle(), size);
	// No text draws or adds nothing, as cairo_show_text and cairo_text_path do for NULL
	public function showText(text:String):Void if (text != null) CairoAbi.showText(requireHandle(), rawBytes(Bytes.ofString(text + "\x00")));
	public function textPath(text:String):Void if (text != null) CairoAbi.textPath(requireHandle(), rawBytes(Bytes.ofString(text + "\x00")));

	public function getFontOptions():NativeCairoFontOptions
		return @:privateAccess NativeCairoFontOptions.wrap(CairoAbi.createFontOptions(requireHandle()));
	public function setFontOptions(options:NativeCairoFontOptions):Void
		@:privateAccess CairoAbi.setFontOptions(requireHandle(), options.handle);

	public function arcNegative(x:Float, y:Float, radius:Float, start:Float, end:Float):Void
		CairoAbi.arcNegative(requireHandle(), x, y, radius, start, end);
	public function relCurveTo(x1:Float, y1:Float, x2:Float, y2:Float, x3:Float, y3:Float):Void
		CairoAbi.relCurveTo(requireHandle(), x1, y1, x2, y2, x3, y3);
	public function relLineTo(x:Float, y:Float):Void CairoAbi.relLineTo(requireHandle(), x, y);
	public function relMoveTo(x:Float, y:Float):Void CairoAbi.relMoveTo(requireHandle(), x, y);
	public function clipPreserve():Void CairoAbi.clipPreserve(requireHandle());
	public function copyPage():Void CairoAbi.copyPage(requireHandle());
	public function showPage():Void CairoAbi.showPage(requireHandle());
	public function clipExtents(x1:Float, y1:Float, x2:Float, y2:Float):Void CairoAbi.clipExtents(requireHandle(), x1, y1, x2, y2);
	public function fillExtents(x1:Float, y1:Float, x2:Float, y2:Float):Void CairoAbi.fillExtents(requireHandle(), x1, y1, x2, y2);
	public function strokeExtents(x1:Float, y1:Float, x2:Float, y2:Float):Void CairoAbi.strokeExtents(requireHandle(), x1, y1, x2, y2);
	public function inClip(x:Float, y:Float):Bool return CairoAbi.inClip(requireHandle(), x, y);
	public function inFill(x:Float, y:Float):Bool return CairoAbi.inFill(requireHandle(), x, y);
	public function inStroke(x:Float, y:Float):Bool return CairoAbi.inStroke(requireHandle(), x, y);
	public function getMiterLimit():Float return CairoAbi.getMiterLimit(requireHandle());
	public function setMiterLimit(value:Float):Void CairoAbi.setMiterLimit(requireHandle(), value);
	public function getTolerance():Float return CairoAbi.getTolerance(requireHandle());
	public function setTolerance(value:Float):Void CairoAbi.setTolerance(requireHandle(), value);
	public function getDashCount():Int return CairoAbi.getDashCount(requireHandle());

	public function getDash():Array<Float>
	{
		final count = getDashCount();
		if (count == 0) return [];
		final bytes = Bytes.alloc(count * 8);
		if (!CairoAbi.getDash(requireHandle(), rawBytes(bytes), count))
			throw new haxe.Exception("Could not read the native Cairo dash array.");
		return [for (index in 0...count) bytes.getDouble(index * 8)];
	}

	public function setDash(dashes:Array<Float>):Void
	{
		final count = dashes.length;
		if (count > Std.int(0x7FFFFFFF / 8)) throw new haxe.Exception("Too many Cairo dashes.");
		final bytes = Bytes.alloc(count * 8);
		for (index in 0...count)
			bytes.setDouble(index * 8, dashes[index]);
		if (!CairoAbi.setDash(requireHandle(), count == 0 ? null : rawBytes(bytes), count))
			throw new haxe.Exception("Could not set the native Cairo dash array.");
	}

	public function showGlyphs<T:{index:Int, x:Float, y:Float}>(glyphs:Array<T>):Void
	{
		final count = glyphs.length;
		if (count == 0) return;
		if (count > Std.int(0x7FFFFFFF / 24)) throw new haxe.Exception("Too many Cairo glyphs.");
		final bytes = Bytes.alloc(count * 24);
		for (i in 0...count)
		{
			final offset = i * 24;
			final glyph = glyphs[i];
			bytes.setInt32(offset, glyph.index);
			bytes.setDouble(offset + 8, glyph.x);
			bytes.setDouble(offset + 16, glyph.y);
		}
		if (!CairoAbi.showGlyphs(requireHandle(), rawBytes(bytes), count))
			throw new haxe.Exception("Could not allocate the native Cairo glyph array.");
	}

	/** The clip (0), fill (1) or stroke (2) extents in user space, as x1, y1, x2 and y2 **/
	public function extents(kind:Int):Array<Float>
	{
		final bytes = Bytes.alloc(32);
		CairoAbi.getExtents(requireHandle(), kind, rawBytes(bytes));
		return [for (index in 0...4) bytes.getDouble(index * 8)];
	}

	public function currentPoint():{x:Float, y:Float}
	{
		final bytes = Bytes.alloc(16);
		CairoAbi.getCurrentPoint(requireHandle(), rawBytes(bytes));
		return {x: bytes.getDouble(0), y: bytes.getDouble(8)};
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
		source.synchronizeShared();
		CairoAbi.paintImage(requireHandle(), source.requireHandle(), alpha, smoothing);
	}

	private function pixelPointer(pixels:Bytes):PixelPointer
	{
		if (pixels == null || pixels.length != width * height * 4)
			throw new haxe.Exception("The Cairo pixel buffer must match the surface dimensions.");
		return rawBytes(pixels);
	}

	private static inline function rawBytes(pixels:Bytes):PixelPointer
	{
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

	public function getMatrix():Array<Float>
	{
		final bytes = Bytes.alloc(6 * 8);
		CairoAbi.getMatrix(requireHandle(), rawBytes(bytes));
		return [for (index in 0...6) bytes.getDouble(index * 8)];
	}

	public function transform(a:Float, b:Float, c:Float, d:Float, tx:Float, ty:Float):Void
	{
		CairoAbi.transform(requireHandle(), a, b, c, d, tx, ty);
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

	public function rotate(amount:Float):Void CairoAbi.rotate(requireHandle(), amount);

	public function save():Void
	{
		CairoAbi.save(requireHandle());
		savedSources.push(sourceBacking);
	}

	public function restore():Void
	{
		CairoAbi.restore(requireHandle());
		if (savedSources.length > 0 && (!hasGroup() || groupDepths[groupDepths.length - 1] != savedSources.length))
			sourceBacking = savedSources.pop();
	}

	public inline function hasGroup():Bool return groupDepths != null && groupDepths.length > 0;

	public function pushGroup(?content:Int):Void
	{
		final context = requireHandle();
		if (content == null) CairoAbi.pushGroup(context); else CairoAbi.pushGroupWithContent(context, content);
		if (CairoAbi.status(context) != 0) return;
		savedSources.push(sourceBacking);
		if (groupDepths == null) groupDepths = [];
		groupDepths.push(savedSources.length);
	}

	public function popGroup():NativeCairoPattern
	{
		final context = requireHandle();
		final pattern = CairoAbi.popGroup(context);
		if (CairoAbi.status(context) == 0) restoreGroupSource();
		return @:privateAccess NativeCairoPattern.wrap(pattern);
	}

	public function popGroupToSource():Void
	{
		final context = requireHandle();
		CairoAbi.popGroupToSource(context);
		if (CairoAbi.status(context) != 0) return;
		restoreGroupSource();
		sourceBacking = null;
	}

	private function restoreGroupSource():Void
	{
		if (!hasGroup()) return;
		final depth = groupDepths.pop() - 1;
		sourceBacking = savedSources[depth];
		savedSources.resize(depth);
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
		sourceBacking = null;
	}

	public function setSourceSurface(surface:CairoImageContext, x:Float, y:Float):Void
	{
		surface.synchronizeShared();
		CairoAbi.setSourceSurface(requireHandle(), surface.requireHandle(), x, y);
		sourceBacking = surface.backing;
	}

	public function getSource():NativeCairoPattern
	{
		return @:privateAccess NativeCairoPattern.wrap(CairoAbi.createPattern(4, requireHandle(), 0, 0, 0, 0, 0, 0), sourceBacking);
	}

	public function setSource(pattern:NativeCairoPattern):Void
	{
		@:privateAccess CairoAbi.setSourcePattern(requireHandle(), pattern.handle);
		sourceBacking = @:privateAccess pattern.backing;
	}

	public function mask(pattern:NativeCairoPattern):Void
	{
		final handle = requireHandle();
		leaveCollector();
		@:privateAccess CairoAbi.mask(handle, pattern.handle);
		enterCollector();
	}

	public function maskSurface(surface:CairoImageContext, x:Float, y:Float):Void
	{
		surface.synchronizeShared();
		final handle = requireHandle();
		final source = surface.requireHandle();
		leaveCollector();
		CairoAbi.maskSurface(handle, source, x, y);
		enterCollector();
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
		final handle = requireHandle();
		leaveCollector();
		CairoAbi.fill(handle);
		enterCollector();
	}

	public function fillPreserve():Void
	{
		final handle = requireHandle();
		leaveCollector();
		CairoAbi.fillPreserve(handle);
		enterCollector();
	}

	public function stroke():Void
	{
		final handle = requireHandle();
		leaveCollector();
		CairoAbi.stroke(handle);
		enterCollector();
	}

	public function strokePreserve():Void
	{
		final handle = requireHandle();
		leaveCollector();
		CairoAbi.strokePreserve(handle);
		enterCollector();
	}

	public function paint():Void
	{
		final handle = requireHandle();
		leaveCollector();
		CairoAbi.paint(handle);
		enterCollector();
	}

	public function paintWithAlpha(alpha:Float):Void
	{
		final handle = requireHandle();
		leaveCollector();
		CairoAbi.paintWithAlpha(handle, alpha);
		enterCollector();
	}

	/**
		Lets the collector run while Cairo fills, strokes, paints or masks, which can take long, as blocking native
		calls do: the work reads only the surfaces' pixels, which this context and its sources keep alive, and
		neither collector moves objects
	**/
	private static inline function leaveCollector():Void
	{
		#if hl hl.Gc.blocking(true); #elseif cpp cpp.vm.Gc.enterGCFreeZone(); #end
	}

	private static inline function enterCollector():Void
	{
		#if hl hl.Gc.blocking(false); #elseif cpp cpp.vm.Gc.exitGCFreeZone(); #end
	}

	private function requireHandle():CairoHandle
	{
		if (handle == null) throw new haxe.Exception("The Cairo image context is closed.");
		return handle;
	}
}

/** Owns one Cairo pattern and keeps the pixels used by an image pattern alive. **/
@:noCompletion
class NativeCairoPattern
{
	private var handle:CairoHandle;
	private var backing:Bytes;

	private function new() {}

	private static inline function wrap(handle:CairoHandle, ?backing:Bytes):NativeCairoPattern
	{
		if (handle == null) throw new haxe.Exception("Could not create a Cairo pattern.");
		final pattern = new NativeCairoPattern();
		pattern.handle = handle;
		pattern.backing = backing;
		#if cpp
		cpp.vm.Gc.setFinalizer(pattern, cpp.Callable.fromStaticFunction(finalize));
		#end
		return pattern;
	}

	#if cpp
	private static function finalize(pattern:NativeCairoPattern):Void CairoAbi.close(pattern.handle);
	#end

	public static function forSurface(surface:CairoImageContext):NativeCairoPattern
	{
		surface.flush();
		return @:privateAccess wrap(CairoAbi.createPattern(3, surface.requireHandle(), 0, 0, 0, 0, 0, 0), surface.backing);
	}

	public static function rgba(r:Float, g:Float, b:Float, a:Float):NativeCairoPattern
	{
		return wrap(CairoAbi.createPattern(0, null, r, g, b, a, 0, 0));
	}

	public static function linear(x0:Float, y0:Float, x1:Float, y1:Float):NativeCairoPattern
	{
		return wrap(CairoAbi.createPattern(1, null, x0, y0, x1, y1, 0, 0));
	}

	public static function radial(x0:Float, y0:Float, radius0:Float, x1:Float, y1:Float, radius1:Float):NativeCairoPattern
	{
		return wrap(CairoAbi.createPattern(2, null, x0, y0, radius0, x1, y1, radius1));
	}

	public function addColorStop(offset:Float, r:Float, g:Float, b:Float, a:Float):Void CairoAbi.patternAddStop(handle, offset, r, g, b, a);
	public function colorStopCount():Int return CairoAbi.patternStopCount(handle);
	public function getExtend():Int return CairoAbi.patternGetExtend(handle);
	public function setExtend(value:Int):Void CairoAbi.patternSetExtend(handle, value);
	public function getFilter():Int return CairoAbi.patternGetFilter(handle);
	public function setFilter(value:Int):Void CairoAbi.patternSetFilter(handle, value);

	public function getMatrix():Array<Float>
	{
		final bytes = Bytes.alloc(6 * 8);
		@:privateAccess CairoAbi.patternGetMatrix(handle, CairoImageContext.rawBytes(bytes));
		return [for (index in 0...6) bytes.getDouble(index * 8)];
	}

	public function setMatrix(a:Float, b:Float, c:Float, d:Float, tx:Float, ty:Float):Void
	{
		CairoAbi.patternSetMatrix(handle, a, b, c, d, tx, ty);
	}
}

/** Owns a Cairo font face reference. Cairo retains its own reference when a context selects the face. **/
@:noCompletion
class NativeCairoFontFace
{
	private var handle:CairoHandle;

	private function new() {}

	private static inline function wrap(handle:CairoHandle):NativeCairoFontFace
	{
		if (handle == null) return null;
		final face = new NativeCairoFontFace();
		face.handle = handle;
		#if cpp
		cpp.vm.Gc.setFinalizer(face, cpp.Callable.fromStaticFunction(finalize));
		#end
		return face;
	}

	#if cpp
	private static function finalize(face:NativeCairoFontFace):Void CairoAbi.close(face.handle);
	#end

	public function status():Int return CairoAbi.fontFaceStatus(handle);
}

enum abstract CairoFontOption(Int) to Int
{
	var ANTIALIAS = 0;
	var HINT_METRICS = 1;
	var HINT_STYLE = 2;
	var SUBPIXEL_ORDER = 3;
}

/**
	The fonts the system has installed, as Lime 8.4 finds them: through fontconfig on Linux, loaded when first asked
	for. A face is given as its index in its file, 0x1F, and the file's path.
**/
@:noCompletion
class NativeSystemFonts
{
	public static function find(family:String, bold:Bool, italic:Bool):String
	{
		if (family == null) return null;
		final name = cString(family);
		var buffer = Bytes.alloc(4096);
		var length = CairoAbi.systemFontFind(raw(name), bold, italic, raw(buffer), buffer.length);
		if (length > buffer.length)
		{
			buffer = Bytes.alloc(length);
			length = CairoAbi.systemFontFind(raw(name), bold, italic, raw(buffer), buffer.length);
		}
		return text(buffer, length);
	}

	public static function fallback(value:String, family:String, bold:Bool, italic:Bool, language:String):String
	{
		if (value == null) return null;
		final characters = cString(value);
		final name = cString(family ?? "");
		final tag = cString(language ?? "");
		var buffer = Bytes.alloc(4096);
		var length = CairoAbi.systemFontFallback(raw(characters), raw(name), bold, italic, raw(tag), raw(buffer), buffer.length);
		if (length > buffer.length)
		{
			buffer = Bytes.alloc(length);
			length = CairoAbi.systemFontFallback(raw(characters), raw(name), bold, italic, raw(tag), raw(buffer), buffer.length);
		}
		return text(buffer, length);
	}

	/** The installed families' names, a line each **/
	public static function names():String
	{
		var buffer = Bytes.alloc(65536);
		var length = CairoAbi.systemFontNames(raw(buffer), buffer.length);
		if (length > buffer.length)
		{
			buffer = Bytes.alloc(length);
			length = CairoAbi.systemFontNames(raw(buffer), buffer.length);
		}
		return text(buffer, length);
	}

	private static function text(buffer:Bytes, length:Int):String
	{
		return length < 0 || length > buffer.length ? null : buffer.getString(0, length);
	}

	private static inline function cString(value:String):Bytes return Bytes.ofString(value + "\x00");

	private static inline function raw(bytes:Bytes):PixelPointer return @:privateAccess CairoImageContext.rawBytes(bytes);
}

/**
	A Lime `Font`'s own FreeType face, as Lime keeps one for the font's life: its size, the design coordinates of its
	variation and its stem darkening are the font's, and `NativeHarfBuzzFont` and `NativeCairoFontFace` made from it
	draw with the same face.
**/
@:noCompletion
@:unreflective
class NativeFreeTypeFont
{
	/** The font file the face was read from **/
	public final bytes:Bytes;

	private var handle:FtFontPointer;

	// The handle is set after, as hxcpp can't construct a class reflectively from a pointer
	private function new(bytes:Bytes)
	{
		this.bytes = bytes;
		#if cpp
		cpp.vm.Gc.setFinalizer(this, cpp.Callable.fromStaticFunction(finalize));
		#end
	}

	#if cpp
	private static function finalize(font:NativeFreeTypeFont):Void
	{
		CairoAbi.ftFontClose(font.handle);
		font.handle = null;
	}
	#end

	/** The face `index` of a font file, or null where FreeType can't read it **/
	public static function open(bytes:Bytes, index:Int = 0):NativeFreeTypeFont
	{
		if (bytes == null || bytes.length == 0 || index < 0) return null;
		final handle = CairoAbi.ftFontOpen(@:privateAccess CairoImageContext.rawBytes(bytes), bytes.length, index);
		if (handle == null) return null;
		final font = new NativeFreeTypeFont(bytes);
		font.handle = handle;
		return font;
	}

	/** Face flags, style flags, glyph count, units per em, ascender, descender, height, underline position and thickness, face count **/
	public function info():Array<Int>
	{
		final record = Bytes.alloc(40);
		if (!CairoAbi.ftFontInfo(handle, @:privateAccess CairoImageContext.rawBytes(record))) return null;
		return [for (i in 0...10) record.getInt32(i * 4)];
	}

	public function familyName():String
	{
		final length = CairoAbi.ftFontFamilyName(handle, null, 0);
		if (length < 0) return null;
		if (length == 0) return "";
		final name = Bytes.alloc(length);
		CairoAbi.ftFontFamilyName(handle, @:privateAccess CairoImageContext.rawBytes(name), length);
		return name.getString(0, length);
	}

	public function glyphIndex(character:Int):Int return CairoAbi.ftFontGlyphIndex(handle, character);

	public function setSize(size:Int, dpi:Int):Void CairoAbi.ftFontSetSize(handle, size, dpi);

	public function glyphMetrics(glyph:Int):Null<{
		height:Int, horizontalX:Int, horizontalY:Int, horizontalAdvance:Int, verticalX:Int, verticalY:Int, verticalAdvance:Int
	}>
	{
		final record = Bytes.alloc(28);
		if (!CairoAbi.ftFontGlyphMetrics(handle, glyph, @:privateAccess CairoImageContext.rawBytes(record))) return null;
		return {
			height: record.getInt32(0),
			horizontalX: record.getInt32(4),
			horizontalY: record.getInt32(8),
			horizontalAdvance: record.getInt32(12),
			verticalX: record.getInt32(16),
			verticalY: record.getInt32(20),
			verticalAdvance: record.getInt32(24)
		};
	}

	/** At the face's size: `flags` -1 as Lime's renderGlyph(), others as renderGlyphWithLoadFlags(); `subpixel` in 64ths of a pixel **/
	public function renderGlyph(glyph:Int, flags:Int, subpixel:Int):Null<{
		width:Int, height:Int, x:Int, y:Int, pixels:Bytes
	}>
	{
		final bounds = Bytes.alloc(16);
		final result = CairoAbi.ftFontRenderGlyph(handle, glyph, flags, subpixel, @:privateAccess CairoImageContext.rawBytes(bounds));
		if (result == null) return null;
		final width = bounds.getInt32(0);
		final height = bounds.getInt32(4);
		var pixels:Bytes;
		var copied:Bool;
		try
		{
			pixels = Bytes.alloc(width * height * 4);
			copied = CairoAbi.copyFTGlyph(result, @:privateAccess CairoImageContext.rawBytes(pixels), pixels.length);
		}
		catch (error:Dynamic)
		{
			CairoAbi.freeFTGlyph(result);
			throw error;
		}
		CairoAbi.freeFTGlyph(result);
		return copied ? {width: width, height: height, x: bounds.getInt32(8), y: bounds.getInt32(12), pixels: pixels} : null;
	}

	/** The font's outlines at 320 points at 72 DPI, auto-hinted or not, as Lime's decompose() reads them, the face left at that size **/
	public function decompose(hinted:Bool):Bytes
	{
		final length = Bytes.alloc(4);
		final result = CairoAbi.ftFontDecompose(handle, hinted, @:privateAccess CairoImageContext.rawBytes(length));
		if (result == null) return null;
		var outline:Bytes;
		var copied:Bool;
		try
		{
			outline = Bytes.alloc(length.getInt32(0));
			copied = CairoAbi.copyFTFont(result, @:privateAccess CairoImageContext.rawBytes(outline), outline.length);
		}
		catch (error:Dynamic)
		{
			CairoAbi.freeFTFont(result);
			throw error;
		}
		CairoAbi.freeFTFont(result);
		return copied ? outline : null;
	}

	/** The axis `tag`, as a big-endian 32-bit tag, set to `coordinate` within its bounds; false where the face has no such axis **/
	public function setVariation(tag:Int, coordinate:Float):Bool return CairoAbi.ftFontSetVariation(handle, tag, coordinate);

	public function styleFlags():Int return CairoAbi.ftFontStyleFlags(handle);

	public function setStemDarkening(enable:Bool):Void CairoAbi.ftFontSetStemDarkening(handle, enable);

	public function setStemDarkeningParameters(parameters:Array<Int>):Void
	{
		if (parameters == null || parameters.length != 8) return;
		final record = Bytes.alloc(32);
		for (i in 0...8) record.setInt32(i * 4, parameters[i]);
		CairoAbi.ftFontSetStemDarkeningParameters(handle, @:privateAccess CairoImageContext.rawBytes(record));
	}

	/** A Cairo face over this face, which takes up its variation when a context is given it **/
	public function cairoFace(loadFlags:Int):NativeCairoFontFace
	{
		return @:privateAccess NativeCairoFontFace.wrap(CairoAbi.ftFontCairoFace(handle, loadFlags));
	}

	@:allow(lime._internal.flight.NativeHarfBuzzFont)
	private function harfBuzzFont():HbFontPointer return CairoAbi.ftFontHbFont(handle);
}

/** Owns an independent Cairo font options object. **/
@:noCompletion
class NativeCairoFontOptions
{
	private var handle:CairoHandle;

	private function new() {}

	private static inline function wrap(handle:CairoHandle):NativeCairoFontOptions
	{
		if (handle == null) throw new haxe.Exception("Could not create Cairo font options.");
		final options = new NativeCairoFontOptions();
		options.handle = handle;
		#if cpp
		cpp.vm.Gc.setFinalizer(options, cpp.Callable.fromStaticFunction(finalize));
		#end
		return options;
	}

	public static function create():NativeCairoFontOptions return wrap(CairoAbi.createFontOptions(null));

	#if cpp
	private static function finalize(options:NativeCairoFontOptions):Void CairoAbi.close(options.handle);
	#end

	public function get(property:CairoFontOption):Int return CairoAbi.fontOptionsGet(handle, property);
	public function set(property:CairoFontOption, value:Int):Void CairoAbi.fontOptionsSet(handle, property, value);
}

@:noCompletion
@:unreflective
class NativeHarfBuzzFont
{
	private var handle:HbFontPointer;

	public function new(bytes:Bytes, index:Int = 0, upem:Int = 0, glyphs:Int = -1, freetype:Bool = false, ftSize:Int = -1,
		?parent:NativeHarfBuzzFont, ?face:NativeFreeTypeFont)
	{
		handle = face != null ? face.harfBuzzFont() : parent == null ? CairoAbi.hbFont(raw(bytes), bytes?.length ?? 0, index, upem, glyphs, freetype,
			ftSize) : CairoAbi.hbSubFont(parent.handle);
		#if cpp
		cpp.vm.Gc.setFinalizer(this, cpp.Callable.fromStaticFunction(finalize));
		#end
	}

	#if cpp
	private static function finalize(font:NativeHarfBuzzFont):Void
	{
		CairoAbi.hbFontClose(font.handle);
		font.handle = null;
	}
	#end

	public function isAvailable():Bool return handle != null;
	public function subFont():NativeHarfBuzzFont return new NativeHarfBuzzFont(null, 0, 0, -1, false, -1, this);
	public function isImmutable():Bool return CairoAbi.hbFontImmutable(handle);
	public function freeze():Void CairoAbi.hbFontFreeze(handle);
	public function setScale(x:Int, y:Int, ppem:Bool):Void CairoAbi.hbFontSetScale(handle, x, y, ppem);
	public function getLoadFlags():Int return CairoAbi.hbFontGetLoadFlags(handle);
	public function setLoadFlags(flags:Int):Void CairoAbi.hbFontSetLoadFlags(handle, flags);
	/** hb_ft_font_changed(), after the size of the FreeType face under the font changes **/
	public function changed():Void CairoAbi.hbFtFontChanged(handle);

	public function scale():{x:Int, y:Int}
	{
		final result = Bytes.alloc(8);
		CairoAbi.hbFontGetScale(handle, raw(result));
		return {x: result.getInt32(0), y: result.getInt32(4)};
	}

	public function ppem():{x:Int, y:Int}
	{
		final result = Bytes.alloc(8);
		CairoAbi.hbFontGetPpem(handle, raw(result));
		return {x: result.getInt32(0), y: result.getInt32(4)};
	}

	/** The glyph HarfBuzz reads from `value`, such as "gid12" or "uni0048", or -1 for none **/
	public function glyphFromString(value:String):Int
	{
		if (value == null || value.length == 0) return -1;
		final bytes = Bytes.ofString(value);
		return CairoAbi.hbFontGlyphFromString(handle, raw(bytes), bytes.length);
	}

	public function glyphToString(glyph:Int):String
	{
		final bytes = Bytes.alloc(1024);
		final length = CairoAbi.hbFontGlyphToString(handle, glyph, raw(bytes), bytes.length);
		return length < 0 ? null : bytes.getString(0, length);
	}

	public function glyphVector(operation:Int, glyph:Int, second:Int, direction:Int):{x:Int, y:Int}
	{
		final bytes = Bytes.alloc(8);
		CairoAbi.hbFontGlyphVector(handle, operation, glyph, second, direction, raw(bytes));
		return {x: bytes.getInt32(0), y: bytes.getInt32(4)};
	}

	/** `features` holds a record of four 32-bit integers for each, the tag, value, start and end (-1 for the end of the buffer) **/
	public function shape(items:Bytes, direction:Int, script:Int, language:String, clusterLevel:Int, flags:Int, replacement:Int,
			?features:Bytes):Bytes
	{
		final size = Bytes.alloc(4);
		final languageBytes = language == null ? null : Bytes.ofString(language + "\x00");
		#if hl hl.Gc.blocking(true); #end
		final result = CairoAbi.hbShape(handle, raw(items), items.length, direction, script, raw(languageBytes), clusterLevel, flags, replacement,
			raw(features), features == null ? 0 : features.length >> 4, raw(size));
		#if hl hl.Gc.blocking(false); #end
		if (result == null) return null;
		try
		{
			final bytes = Bytes.alloc(size.getInt32(0));
			CairoAbi.hbShapeCopy(result, raw(bytes), bytes.length);
			CairoAbi.hbShapeFree(result);
			return bytes;
		}
		catch (error:Dynamic)
		{
			CairoAbi.hbShapeFree(result);
			throw error;
		}
	}

	private static inline function raw(bytes:Bytes):HbBytePointer
	{
		if (bytes == null || bytes.length == 0) return null;
		return #if hl bytes.getData().bytes #else cpp.Pointer.ofArray(bytes.getData()).raw #end;
	}
}

@:build(lime._internal.flight.NativeBindingBuild.link("native/cairo", "openfl_cairo", null, null, ["cairo", "pixman", "freetype", "harfbuzz", "png", "zlib"]))
#if cpp
@:include("openfl_cairo.h")
#end
private extern class CairoAbi
{
	#if hl @:hlNative("openfl_cairo", "hb_font") #else @:native("openfl_cairo_hb_font") #end
	static function hbFont(bytes:HbBytePointer, length:Int, index:Int, upem:Int, glyphs:Int, freetype:Bool, ftSize:Int):HbFontPointer;

	#if hl @:hlNative("openfl_cairo", "hb_sub_font") #else @:native("openfl_cairo_hb_sub_font") #end
	static function hbSubFont(font:HbFontPointer):HbFontPointer;

	#if cpp @:native("openfl_cairo_hb_font_close") static function hbFontClose(font:HbFontPointer):Void; #end

	#if hl @:hlNative("openfl_cairo", "hb_font_immutable") #else @:native("openfl_cairo_hb_font_immutable") #end
	static function hbFontImmutable(font:HbFontPointer):Bool;

	#if hl @:hlNative("openfl_cairo", "hb_font_freeze") #else @:native("openfl_cairo_hb_font_freeze") #end
	static function hbFontFreeze(font:HbFontPointer):Void;

	#if hl @:hlNative("openfl_cairo", "hb_font_get_ppem") #else @:native("openfl_cairo_hb_font_get_ppem") #end
	static function hbFontGetPpem(font:HbFontPointer, result:HbBytePointer):Void;

	#if hl @:hlNative("openfl_cairo", "hb_font_get_scale") #else @:native("openfl_cairo_hb_font_get_scale") #end
	static function hbFontGetScale(font:HbFontPointer, result:HbBytePointer):Void;

	#if hl @:hlNative("openfl_cairo", "hb_font_set_scale") #else @:native("openfl_cairo_hb_font_set_scale") #end
	static function hbFontSetScale(font:HbFontPointer, x:Int, y:Int, ppem:Bool):Void;

	#if hl @:hlNative("openfl_cairo", "hb_font_get_load_flags") #else @:native("openfl_cairo_hb_font_get_load_flags") #end
	static function hbFontGetLoadFlags(font:HbFontPointer):Int;

	#if hl @:hlNative("openfl_cairo", "hb_font_set_load_flags") #else @:native("openfl_cairo_hb_font_set_load_flags") #end
	static function hbFontSetLoadFlags(font:HbFontPointer, flags:Int):Void;

	#if hl @:hlNative("openfl_cairo", "hb_font_glyph_from_string") #else @:native("openfl_cairo_hb_font_glyph_from_string") #end
	static function hbFontGlyphFromString(font:HbFontPointer, text:HbBytePointer, length:Int):Int;

	#if hl @:hlNative("openfl_cairo", "hb_font_glyph_to_string") #else @:native("openfl_cairo_hb_font_glyph_to_string") #end
	static function hbFontGlyphToString(font:HbFontPointer, glyph:Int, result:HbBytePointer, capacity:Int):Int;

	#if hl @:hlNative("openfl_cairo", "hb_font_glyph_vector") #else @:native("openfl_cairo_hb_font_glyph_vector") #end
	static function hbFontGlyphVector(font:HbFontPointer, operation:Int, glyph:Int, second:Int, direction:Int, result:HbBytePointer):Void;

	#if hl @:hlNative("openfl_cairo", "hb_shape") #else @:native("openfl_cairo_hb_shape") #end
	static function hbShape(font:HbFontPointer, items:HbBytePointer, length:Int, direction:Int, script:Int, language:HbBytePointer,
		clusterLevel:Int, flags:Int, replacement:Int, features:HbBytePointer, featureCount:Int, size:HbBytePointer):CairoHandle;

	#if hl @:hlNative("openfl_cairo", "hb_shape_copy") #else @:native("openfl_cairo_hb_shape_copy") #end
	static function hbShapeCopy(result:CairoHandle, destination:HbBytePointer, length:Int):Void;

	#if hl @:hlNative("openfl_cairo", "hb_shape_free") #else @:native("openfl_cairo_hb_shape_free") #end
	static function hbShapeFree(result:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "copy_ft_glyph") #else @:native("openfl_cairo_copy_ft_glyph") #end
	static function copyFTGlyph(handle:CairoHandle, destination:PixelPointer, length:Int):Bool;

	#if hl @:hlNative("openfl_cairo", "free_ft_glyph") #else @:native("openfl_cairo_free_ft_glyph") #end
	static function freeFTGlyph(handle:CairoHandle):Void;
	#if hl @:hlNative("openfl_cairo", "system_font_find") #else @:native("openfl_cairo_system_font_find") #end
	static function systemFontFind(family:PixelPointer, bold:Bool, italic:Bool, destination:PixelPointer, capacity:Int):Int;
	#if hl @:hlNative("openfl_cairo", "system_font_fallback") #else @:native("openfl_cairo_system_font_fallback") #end
	static function systemFontFallback(text:PixelPointer, family:PixelPointer, bold:Bool, italic:Bool, language:PixelPointer,
		destination:PixelPointer, capacity:Int):Int;
	#if hl @:hlNative("openfl_cairo", "system_font_names") #else @:native("openfl_cairo_system_font_names") #end
	static function systemFontNames(destination:PixelPointer, capacity:Int):Int;
	#if hl @:hlNative("openfl_cairo", "ft_font_open") #else @:native("openfl_cairo_ft_font_open") #end
	static function ftFontOpen(bytes:PixelPointer, length:Int, index:Int):FtFontPointer;
	#if cpp @:native("openfl_cairo_ft_font_close") static function ftFontClose(font:FtFontPointer):Void; #end
	#if hl @:hlNative("openfl_cairo", "ft_font_info") #else @:native("openfl_cairo_ft_font_info") #end
	static function ftFontInfo(font:FtFontPointer, destination:PixelPointer):Bool;
	#if hl @:hlNative("openfl_cairo", "ft_font_family_name") #else @:native("openfl_cairo_ft_font_family_name") #end
	static function ftFontFamilyName(font:FtFontPointer, destination:PixelPointer, capacity:Int):Int;
	#if hl @:hlNative("openfl_cairo", "ft_font_glyph_index") #else @:native("openfl_cairo_ft_font_glyph_index") #end
	static function ftFontGlyphIndex(font:FtFontPointer, character:Int):Int;
	#if hl @:hlNative("openfl_cairo", "ft_font_set_size") #else @:native("openfl_cairo_ft_font_set_size") #end
	static function ftFontSetSize(font:FtFontPointer, size:Int, dpi:Int):Void;
	#if hl @:hlNative("openfl_cairo", "ft_font_glyph_metrics") #else @:native("openfl_cairo_ft_font_glyph_metrics") #end
	static function ftFontGlyphMetrics(font:FtFontPointer, glyph:Int, destination:PixelPointer):Bool;
	#if hl @:hlNative("openfl_cairo", "ft_font_render_glyph") #else @:native("openfl_cairo_ft_font_render_glyph") #end
	static function ftFontRenderGlyph(font:FtFontPointer, glyph:Int, flags:Int, subpixel:Int, bounds:PixelPointer):CairoHandle;
	#if hl @:hlNative("openfl_cairo", "ft_font_decompose") #else @:native("openfl_cairo_ft_font_decompose") #end
	static function ftFontDecompose(font:FtFontPointer, hinted:Bool, resultLength:PixelPointer):CairoHandle;
	#if hl @:hlNative("openfl_cairo", "ft_font_set_variation") #else @:native("openfl_cairo_ft_font_set_variation") #end
	static function ftFontSetVariation(font:FtFontPointer, tag:Int, coordinate:Float):Bool;
	#if hl @:hlNative("openfl_cairo", "ft_font_style_flags") #else @:native("openfl_cairo_ft_font_style_flags") #end
	static function ftFontStyleFlags(font:FtFontPointer):Int;
	#if hl @:hlNative("openfl_cairo", "ft_font_set_stem_darkening") #else @:native("openfl_cairo_ft_font_set_stem_darkening") #end
	static function ftFontSetStemDarkening(font:FtFontPointer, enable:Bool):Void;
	#if hl @:hlNative("openfl_cairo", "ft_font_set_stem_darkening_parameters") #else @:native("openfl_cairo_ft_font_set_stem_darkening_parameters") #end
	static function ftFontSetStemDarkeningParameters(font:FtFontPointer, parameters:PixelPointer):Void;
	#if hl @:hlNative("openfl_cairo", "ft_font_cairo_face") #else @:native("openfl_cairo_ft_font_cairo_face") #end
	static function ftFontCairoFace(font:FtFontPointer, loadFlags:Int):CairoHandle;
	#if hl @:hlNative("openfl_cairo", "ft_font_hb_font") #else @:native("openfl_cairo_ft_font_hb_font") #end
	static function ftFontHbFont(font:FtFontPointer):HbFontPointer;
	#if hl @:hlNative("openfl_cairo", "hb_ft_font_changed") #else @:native("openfl_cairo_hb_ft_font_changed") #end
	static function hbFtFontChanged(font:HbFontPointer):Void;
	#if hl @:hlNative("openfl_cairo", "copy_ft_font") #else @:native("openfl_cairo_copy_ft_font") #end
	static function copyFTFont(handle:CairoHandle, destination:PixelPointer, length:Int):Bool;
	#if hl @:hlNative("openfl_cairo", "free_ft_font") #else @:native("openfl_cairo_free_ft_font") #end
	static function freeFTFont(handle:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "version") #else @:native("openfl_cairo_version") #end
	static function version():Int;

	#if hl @:hlNative("openfl_cairo", "version_string") #else @:native("openfl_cairo_version_string") #end
	static function versionString(destination:PixelPointer, capacity:Int):Int;

	#if hl @:hlNative("openfl_cairo", "create_font_options") #else @:native("openfl_cairo_create_font_options") #end
	static function createFontOptions(context:CairoHandle):CairoHandle;

	#if hl @:hlNative("openfl_cairo", "set_font_options") #else @:native("openfl_cairo_set_font_options") #end
	static function setFontOptions(context:CairoHandle, options:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "font_options_get") #else @:native("openfl_cairo_font_options_get") #end
	static function fontOptionsGet(options:CairoHandle, property:Int):Int;

	#if hl @:hlNative("openfl_cairo", "font_options_set") #else @:native("openfl_cairo_font_options_set") #end
	static function fontOptionsSet(options:CairoHandle, property:Int, value:Int):Void;

	#if hl @:hlNative("openfl_cairo", "arc_negative") #else @:native("openfl_cairo_arc_negative") #end
	static function arcNegative(context:CairoHandle, x:Float, y:Float, radius:Float, start:Float, end:Float):Void;

	#if hl @:hlNative("openfl_cairo", "rel_curve_to") #else @:native("openfl_cairo_rel_curve_to") #end
	static function relCurveTo(context:CairoHandle, x1:Float, y1:Float, x2:Float, y2:Float, x3:Float, y3:Float):Void;

	#if hl @:hlNative("openfl_cairo", "rel_move_to") #else @:native("openfl_cairo_rel_move_to") #end
	static function relMoveTo(context:CairoHandle, x:Float, y:Float):Void;

	#if hl @:hlNative("openfl_cairo", "rel_line_to") #else @:native("openfl_cairo_rel_line_to") #end
	static function relLineTo(context:CairoHandle, x:Float, y:Float):Void;

	#if hl @:hlNative("openfl_cairo", "in_clip") #else @:native("openfl_cairo_in_clip") #end
	static function inClip(context:CairoHandle, x:Float, y:Float):Bool;

	#if hl @:hlNative("openfl_cairo", "in_fill") #else @:native("openfl_cairo_in_fill") #end
	static function inFill(context:CairoHandle, x:Float, y:Float):Bool;

	#if hl @:hlNative("openfl_cairo", "in_stroke") #else @:native("openfl_cairo_in_stroke") #end
	static function inStroke(context:CairoHandle, x:Float, y:Float):Bool;

	#if hl @:hlNative("openfl_cairo", "clip_preserve") #else @:native("openfl_cairo_clip_preserve") #end
	static function clipPreserve(context:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "copy_page") #else @:native("openfl_cairo_copy_page") #end
	static function copyPage(context:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "show_page") #else @:native("openfl_cairo_show_page") #end
	static function showPage(context:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "clip_extents") #else @:native("openfl_cairo_clip_extents") #end
	static function clipExtents(context:CairoHandle, x1:Float, y1:Float, x2:Float, y2:Float):Void;

	#if hl @:hlNative("openfl_cairo", "fill_extents") #else @:native("openfl_cairo_fill_extents") #end
	static function fillExtents(context:CairoHandle, x1:Float, y1:Float, x2:Float, y2:Float):Void;

	#if hl @:hlNative("openfl_cairo", "stroke_extents") #else @:native("openfl_cairo_stroke_extents") #end
	static function strokeExtents(context:CairoHandle, x1:Float, y1:Float, x2:Float, y2:Float):Void;

	#if hl @:hlNative("openfl_cairo", "get_miter_limit") #else @:native("openfl_cairo_get_miter_limit") #end
	static function getMiterLimit(context:CairoHandle):Float;

	#if hl @:hlNative("openfl_cairo", "set_miter_limit") #else @:native("openfl_cairo_set_miter_limit") #end
	static function setMiterLimit(context:CairoHandle, value:Float):Void;

	#if hl @:hlNative("openfl_cairo", "get_tolerance") #else @:native("openfl_cairo_get_tolerance") #end
	static function getTolerance(context:CairoHandle):Float;

	#if hl @:hlNative("openfl_cairo", "set_tolerance") #else @:native("openfl_cairo_set_tolerance") #end
	static function setTolerance(context:CairoHandle, value:Float):Void;

	#if hl @:hlNative("openfl_cairo", "get_dash_count") #else @:native("openfl_cairo_get_dash_count") #end
	static function getDashCount(context:CairoHandle):Int;

	#if hl @:hlNative("openfl_cairo", "get_dash") #else @:native("openfl_cairo_get_dash") #end
	static function getDash(context:CairoHandle, destination:PixelPointer, count:Int):Bool;

	#if hl @:hlNative("openfl_cairo", "set_dash") #else @:native("openfl_cairo_set_dash") #end
	static function setDash(context:CairoHandle, source:PixelPointer, count:Int):Bool;

	#if hl @:hlNative("openfl_cairo", "get_font_face") #else @:native("openfl_cairo_get_font_face") #end
	static function getFontFace(context:CairoHandle):CairoHandle;

	#if hl @:hlNative("openfl_cairo", "set_font_face") #else @:native("openfl_cairo_set_font_face") #end
	static function setFontFace(context:CairoHandle, font:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "font_face_status") #else @:native("openfl_cairo_font_face_status") #end
	static function fontFaceStatus(font:CairoHandle):Int;

	#if hl @:hlNative("openfl_cairo", "set_font_size") #else @:native("openfl_cairo_set_font_size") #end
	static function setFontSize(context:CairoHandle, size:Float):Void;

	#if hl @:hlNative("openfl_cairo", "show_glyphs") #else @:native("openfl_cairo_show_glyphs") #end
	static function showGlyphs(context:CairoHandle, glyphs:PixelPointer, count:Int):Bool;

	#if hl @:hlNative("openfl_cairo", "show_text") #else @:native("openfl_cairo_show_text") #end
	static function showText(context:CairoHandle, text:PixelPointer):Void;

	#if hl @:hlNative("openfl_cairo", "text_path") #else @:native("openfl_cairo_text_path") #end
	static function textPath(context:CairoHandle, text:PixelPointer):Void;

	#if hl @:hlNative("openfl_cairo", "context_for_group_target") #else @:native("openfl_cairo_context_for_group_target") #end
	static function contextForGroupTarget(context:CairoHandle):CairoHandle;

	#if hl @:hlNative("openfl_cairo", "surface_format") #else @:native("openfl_cairo_surface_format") #end
	static function surfaceFormat(context:CairoHandle):Int;

	#if hl @:hlNative("openfl_cairo", "surface_width") #else @:native("openfl_cairo_surface_width") #end
	static function surfaceWidth(context:CairoHandle):Int;

	#if hl @:hlNative("openfl_cairo", "surface_height") #else @:native("openfl_cairo_surface_height") #end
	static function surfaceHeight(context:CairoHandle):Int;

	#if hl @:hlNative("openfl_cairo", "surface_stride") #else @:native("openfl_cairo_surface_stride") #end
	static function surfaceStride(context:CairoHandle):Int;

	#if hl @:hlNative("openfl_cairo", "surface_data") #else @:native("openfl_cairo_surface_data") #end
	static function surfaceData(context:CairoHandle):CairoSurfacePixels;

	#if hl @:hlNative("openfl_cairo", "mark_dirty") #else @:native("openfl_cairo_mark_dirty") #end
	static function markDirty(context:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "push_group") #else @:native("openfl_cairo_push_group") #end
	static function pushGroup(context:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "push_group_with_content") #else @:native("openfl_cairo_push_group_with_content") #end
	static function pushGroupWithContent(context:CairoHandle, content:Int):Void;

	#if hl @:hlNative("openfl_cairo", "pop_group") #else @:native("openfl_cairo_pop_group") #end
	static function popGroup(context:CairoHandle):CairoHandle;

	#if hl @:hlNative("openfl_cairo", "pop_group_to_source") #else @:native("openfl_cairo_pop_group_to_source") #end
	static function popGroupToSource(context:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "mask") #else @:native("openfl_cairo_mask") #end
	static function mask(context:CairoHandle, pattern:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "mask_surface") #else @:native("openfl_cairo_mask_surface") #end
	static function maskSurface(context:CairoHandle, surface:CairoHandle, x:Float, y:Float):Void;

	#if hl @:hlNative("openfl_cairo", "create") #else @:native("openfl_cairo_create") #end
	static function create(width:Int, height:Int):CairoHandle;

	#if hl @:hlNative("openfl_cairo", "create_for_data") #else @:native("openfl_cairo_create_for_data") #end
	static function createForData(pixels:PixelPointer, offset:Int, length:Int, format:Int, width:Int, height:Int, stride:Int):CairoHandle;

	#if hl @:hlNative("openfl_cairo", "context_for_surface") #else @:native("openfl_cairo_context_for_surface") #end
	static function contextForSurface(surface:CairoHandle):CairoHandle;

	#if hl @:hlNative("openfl_cairo", "stride_for_width") #else @:native("openfl_cairo_stride_for_width") #end
	static function strideForWidth(format:Int, width:Int):Int;

	#if hl @:hlNative("openfl_cairo", "flush") #else @:native("openfl_cairo_flush") #end
	static function flush(context:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "status") #else @:native("openfl_cairo_status") #end
	static function status(context:CairoHandle):Int;

	#if hl @:hlNative("openfl_cairo", "get_operator") #else @:native("openfl_cairo_get_operator") #end
	static function getOperator(context:CairoHandle):Int;

	#if hl @:hlNative("openfl_cairo", "get_antialias") #else @:native("openfl_cairo_get_antialias") #end
	static function getAntialias(context:CairoHandle):Int;

	#if hl @:hlNative("openfl_cairo", "get_fill_rule") #else @:native("openfl_cairo_get_fill_rule") #end
	static function getFillRule(context:CairoHandle):Int;

	#if hl @:hlNative("openfl_cairo", "set_fill_rule") #else @:native("openfl_cairo_set_fill_rule") #end
	static function setFillRule(context:CairoHandle, value:Int):Void;

	#if hl @:hlNative("openfl_cairo", "get_line_cap") #else @:native("openfl_cairo_get_line_cap") #end
	static function getLineCap(context:CairoHandle):Int;

	#if hl @:hlNative("openfl_cairo", "set_line_cap") #else @:native("openfl_cairo_set_line_cap") #end
	static function setLineCap(context:CairoHandle, value:Int):Void;

	#if hl @:hlNative("openfl_cairo", "get_line_join") #else @:native("openfl_cairo_get_line_join") #end
	static function getLineJoin(context:CairoHandle):Int;

	#if hl @:hlNative("openfl_cairo", "set_line_join") #else @:native("openfl_cairo_set_line_join") #end
	static function setLineJoin(context:CairoHandle, value:Int):Void;

	#if hl @:hlNative("openfl_cairo", "has_current_point") #else @:native("openfl_cairo_has_current_point") #end
	static function hasCurrentPoint(context:CairoHandle):Bool;

	#if hl @:hlNative("openfl_cairo", "get_current_point") #else @:native("openfl_cairo_get_current_point") #end
	static function getCurrentPoint(context:CairoHandle, destination:PixelPointer):Void;

	#if hl @:hlNative("openfl_cairo", "get_extents") #else @:native("openfl_cairo_get_extents") #end
	static function getExtents(context:CairoHandle, kind:Int, destination:PixelPointer):Void;

	#if hl @:hlNative("openfl_cairo", "rotate") #else @:native("openfl_cairo_rotate") #end
	static function rotate(context:CairoHandle, amount:Float):Void;

	#if hl @:hlNative("openfl_cairo", "set_source_surface") #else @:native("openfl_cairo_set_source_surface") #end
	static function setSourceSurface(context:CairoHandle, source:CairoHandle, x:Float, y:Float):Void;

	#if hl @:hlNative("openfl_cairo", "create_pattern") #else @:native("openfl_cairo_create_pattern") #end
	static function createPattern(type:Int, source:CairoHandle, a:Float, b:Float, c:Float, d:Float, e:Float, f:Float):CairoHandle;

	#if hl @:hlNative("openfl_cairo", "set_source_pattern") #else @:native("openfl_cairo_set_source_pattern") #end
	static function setSourcePattern(context:CairoHandle, pattern:CairoHandle):Void;

	#if hl @:hlNative("openfl_cairo", "pattern_add_stop") #else @:native("openfl_cairo_pattern_add_stop") #end
	static function patternAddStop(pattern:CairoHandle, offset:Float, r:Float, g:Float, b:Float, a:Float):Void;

	#if hl @:hlNative("openfl_cairo", "pattern_stop_count") #else @:native("openfl_cairo_pattern_stop_count") #end
	static function patternStopCount(pattern:CairoHandle):Int;

	#if hl @:hlNative("openfl_cairo", "pattern_get_extend") #else @:native("openfl_cairo_pattern_get_extend") #end
	static function patternGetExtend(pattern:CairoHandle):Int;

	#if hl @:hlNative("openfl_cairo", "pattern_set_extend") #else @:native("openfl_cairo_pattern_set_extend") #end
	static function patternSetExtend(pattern:CairoHandle, value:Int):Void;

	#if hl @:hlNative("openfl_cairo", "pattern_get_filter") #else @:native("openfl_cairo_pattern_get_filter") #end
	static function patternGetFilter(pattern:CairoHandle):Int;

	#if hl @:hlNative("openfl_cairo", "pattern_set_filter") #else @:native("openfl_cairo_pattern_set_filter") #end
	static function patternSetFilter(pattern:CairoHandle, value:Int):Void;

	#if hl @:hlNative("openfl_cairo", "pattern_get_matrix") #else @:native("openfl_cairo_pattern_get_matrix") #end
	static function patternGetMatrix(pattern:CairoHandle, destination:PixelPointer):Void;

	#if hl @:hlNative("openfl_cairo", "pattern_set_matrix") #else @:native("openfl_cairo_pattern_set_matrix") #end
	static function patternSetMatrix(pattern:CairoHandle, a:Float, b:Float, c:Float, d:Float, tx:Float, ty:Float):Void;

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

	#if hl @:hlNative("openfl_cairo", "get_matrix") #else @:native("openfl_cairo_get_matrix") #end
	static function getMatrix(context:CairoHandle, destination:PixelPointer):Void;

	#if hl @:hlNative("openfl_cairo", "transform") #else @:native("openfl_cairo_transform") #end
	static function transform(context:CairoHandle, a:Float, b:Float, c:Float, d:Float, tx:Float, ty:Float):Void;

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
