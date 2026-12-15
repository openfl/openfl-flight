import lime.graphics.cairo.Cairo;
import lime.graphics.cairo.CairoFormat;
import lime.graphics.cairo.CairoImageSurface;
import lime.system.System;
import lime.graphics.cairo.CairoOperator;
import lime.utils.UInt8Array;
import openfl.display.BitmapData;

/**
	BitmapData.getSurface returns one writable Cairo view of the bitmap.
	Expected values come from guarded OpenFL 9.5.2 with Lime 8.3.2 on
	HashLink, where the surface wraps the bitmap's own BGRA buffer.
**/
class CairoSharedSurfaceProbe
{
	static final failures:Array<String> = [];

	static function main():Void
	{
		final bitmap = new BitmapData(4, 1, true, 0);
		final surface:CairoImageSurface = bitmap.getSurface();
		check("same surface", bitmap.getSurface() == surface, true);
		check("format", surface.format == CairoFormat.ARGB32, true);
		check("width", surface.width, 4);
		check("height", surface.height, 1);
		check("stride", surface.stride, 16);

		// BitmapData writes reach Cairo memory after a flush.
		bitmap.setPixel32(0, 0, 0x80FF0000);
		surface.flush();
		check("bitmap write in surface", pixel(surface, 0), "80800000");

		// Cairo writes reach the BitmapData after a flush.
		var cairo = new Cairo(surface);
		cairo.setSourceRGBA(0, 0, 1, 1);
		cairo.rectangle(1, 0, 1, 1);
		cairo.fill();
		surface.flush();
		check("cairo write in bitmap", hex(bitmap.getPixel32(1, 0)), "FF0000FF");
		check("earlier bitmap write kept", hex(bitmap.getPixel32(0, 0)), "80FF0000");

		// Cairo reads current BitmapData pixels when it uses the surface as a source.
		bitmap.setPixel32(2, 0, 0xFF00FF00);
		final copy = new CairoImageSurface(CairoFormat.ARGB32, 4, 1);
		final copier = new Cairo(copy);
		copier.setSourceSurface(surface, 0, 0);
		copier.paint();
		copy.flush();
		check("source sees bitmap write", pixel(copy, 2), "FF00FF00");
		check("source sees cairo write", pixel(copy, 1), "FF0000FF");

		// Separate pixels changed on both sides survive one flush.
		cairo = new Cairo(surface);
		bitmap.setPixel32(3, 0, 0xFFFFFFFF);
		cairo.setSourceRGBA(1, 1, 0, 1);
		cairo.rectangle(0, 0, 1, 1);
		cairo.fill();
		surface.flush();
		check("both sides cairo pixel", hex(bitmap.getPixel32(0, 0)), "FFFFFF00");
		check("both sides bitmap pixel", hex(bitmap.getPixel32(3, 0)), "FFFFFFFF");
		check("both sides surface", pixel(surface, 3), "FFFFFFFF");

		// The surface follows public whole-bitmap operations.
		bitmap.fillRect(bitmap.rect, 0x40000080);
		surface.flush();
		check("fillRect in surface", pixel(surface, 1), "40000020");

		final opaque = new BitmapData(2, 1, false, 0x336699);
		final opaqueSurface:CairoImageSurface = opaque.getSurface();
		check("opaque format", opaqueSurface.format == CairoFormat.ARGB32, true);
		check("opaque surface", pixel(opaqueSurface, 0), "FF336699");
		cairo = new Cairo(opaqueSurface);
		cairo.setSourceRGBA(1, 0, 0, 0.5);
		cairo.paint();
		opaqueSurface.flush();
		check("opaque cairo write", hex(opaque.getPixel32(0, 0)), "FF99334C");

		final disposed = new BitmapData(1, 1, true, 0xFFFFFFFF);
		final disposedSurface = disposed.getSurface();
		disposed.disposeImage();
		check("disposeImage surface", disposed.getSurface() == null, true);
		disposed.dispose();
		check("dispose surface", disposed.getSurface() == null, true);
		check("surface outlives dispose", pixel(disposedSurface, 0), "FFFFFFFF");

		if (failures.length > 0)
		{
			Sys.println("FAIL CairoSharedSurfaceProbe\n" + failures.join("\n"));
			Sys.exit(1);
		}
		Sys.println("PASS BitmapData Cairo surface is shared and writable in both directions");
	}

	// Reads Cairo memory through a surface over bytes the probe owns.
	static function pixel(surface:CairoImageSurface, x:Int):String
	{
		final pixels = new UInt8Array(4);
		final reader = CairoImageSurface.create(pixels, CairoFormat.ARGB32, 1, 1, 4);
		final cairo = new Cairo(reader);
		cairo.setOperator(CairoOperator.SOURCE);
		cairo.setSourceSurface(surface, -x, 0);
		cairo.paint();
		reader.flush();
		final value = switch (System.endianness)
		{
			case BIG_ENDIAN: (pixels[0] << 24) | (pixels[1] << 16) | (pixels[2] << 8) | pixels[3];
			case LITTLE_ENDIAN: (pixels[3] << 24) | (pixels[2] << 16) | (pixels[1] << 8) | pixels[0];
		};
		return hex(value);
	}

	static inline function hex(value:Int):String return StringTools.hex(value, 8);

	static function check(name:String, actual:Dynamic, expected:Dynamic):Void
	{
		Sys.println('SURFACE $name $actual');
		if (actual != expected) failures.push('$name: $actual, expected $expected');
	}
}
