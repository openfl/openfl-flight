import lime.graphics.cairo.CairoFormat;
import lime.system.System;
import lime.utils.Bytes;
import openfl.display._internal.BitmapStorage;

class CairoStorageProbe
{
	static function main():Void
	{
		final bitmap = BitmapStorage.createPremultiplied(2, 1, 0x20100880);
		BitmapStorage.write(bitmap, 1, 0, 0x0A3664FF);
		final surface = BitmapStorage.toCairoSurface(bitmap, 2, 1);
		BitmapStorage.dispose(bitmap);
		if (surface == null || surface.width != 2 || surface.height != 1 || surface.format != CairoFormat.ARGB32)
			throw "Cairo surface dimensions or format differ.";
		final actual = Bytes.__fromNativePointer(surface.data, surface.stride);
		final expected = switch (System.endianness)
		{
			case BIG_ENDIAN: [128, 32, 16, 8, 255, 10, 54, 100];
			case LITTLE_ENDIAN: [8, 16, 32, 128, 100, 54, 10, 255];
		};
		for (i in 0...expected.length)
		{
			if (actual.get(i) != expected[i]) throw 'Cairo byte $i was ${actual.get(i)}, expected ${expected[i]}.';
		}
		Sys.println("PASS Cairo surface premultiplied ARGB32 and independent lifetime");
	}
}
