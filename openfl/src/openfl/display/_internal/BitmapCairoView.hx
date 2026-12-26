package openfl.display._internal;

#if (lime_flight && lime_cairo && flight >= "0.6.0" && (hl || cpp))
import lime._internal.flight.CairoImageContext;
import haxe.io.Bytes;
import lime.graphics.cairo.CairoFormat;
import lime.graphics.cairo.CairoImageSurface;
import openfl.geom.Rectangle;

/**
	A writable Cairo ARGB32 view of a BitmapData.

	OpenFL 9.5.2 gives Cairo the bitmap's own pixel buffer, so writes on
	either side are visible to the other after a flush. Flight stores packed
	RGBA, which no Cairo format can address, so this view keeps its own
	surface and exchanges changes with the Flight bitmap. The exchange runs
	when the surface flushes, before Cairo reads it or draws into it, when
	`getSurface` returns it and before a texture upload. Pixels changed on
	only one side since the last exchange are copied to the other. Where
	both sides changed the same pixel, the Cairo write wins.
**/
@:noCompletion
@:access(openfl.display.BitmapData)
class BitmapCairoView
{
	public final surface:CairoImageSurface;

	private final owner:BitmapData;
	private final context:CairoImageContext;
	private final width:Int;
	private final height:Int;
	// Packed premultiplied RGBA that both sides held after the last exchange.
	private var common:Bytes;

	public function new(owner:BitmapData)
	{
		this.owner = owner;
		width = owner.width;
		height = owner.height;
		surface = new CairoImageSurface(CairoFormat.ARGB32, width, height);
		context = (cast surface : {final context:CairoImageContext;}).context;
		common = Bytes.alloc(width * height * 4);
		context.synchronize = exchange;
		exchange();
	}

	public function detach():Void
	{
		context.synchronize = null;
	}

	public function exchange():Void
	{
		final bitmap = owner.__bitmap;
		if (bitmap == null || owner.width != width || owner.height != height) return;
		final cairo = Bytes.alloc(common.length);
		context.copyPixels(cairo);
		final flight = BitmapStorage.readRegion(bitmap, 0, 0, width, height);
		final cairoChanged = cairo.compare(common) != 0;
		final flightChanged = flight.compare(common) != 0;
		if (!cairoChanged && !flightChanged) return;

		var result = cairoChanged ? cairo : flight;
		if (cairoChanged && flightChanged)
		{
			result = flight.sub(0, flight.length);
			var offset = 0;
			while (offset < result.length)
			{
				final value = cairo.getInt32(offset);
				if (value != common.getInt32(offset)) result.setInt32(offset, value);
				offset += 4;
			}
		}
		if (!owner.transparent && cairoChanged)
		{
			// An opaque BitmapData has no alpha channel, as with Cairo RGB24.
			if (result == cairo) result = cairo.sub(0, cairo.length);
			var offset = 3;
			while (offset < result.length)
			{
				result.set(offset, 0xFF);
				offset += 4;
			}
		}

		if (result.compare(flight) != 0) BitmapStorage.writeRegion(bitmap, new Rectangle(0, 0, width, height), result);
		if (result.compare(cairo) != 0) context.replacePixels(result);
		common = result;
	}
}
#end
