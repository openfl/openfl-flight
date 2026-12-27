import haxe.io.Bytes;
import openfl.display.Application;
import openfl.display.BitmapData;
import openfl.display._internal.BitmapStorage;
import openfl.display._internal.NativeBitmapOperations;
import openfl.geom.ColorTransform;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.utils.ByteArray;

/**
	Per-pixel BitmapData operations on 1024x1024, HashLink: the shipped path (overlay or existing Haxe)
	against the other implementation of the same rule, plus how many pixels the two disagree on.
**/
@:access(openfl.display.BitmapData)
class NativeBitmapOpsBench
{
	static inline var SIZE = 1024;

	static function main():Void
	{
		final app = new Application();
		final window = app.createWindow(cast {width: 16, height: 16, title: "Bitmap ops bench", flightBackend: Sys.getEnv("OPENFL_FLIGHT_TEST_BACKEND")});
		final rect = new Rectangle(0, 0, SIZE, SIZE);
		final pattern = new ByteArray();
		for (y in 0...SIZE) for (x in 0...SIZE) pattern.writeUnsignedInt((((x * 7 + y) & 0xFF) << 24) | ((x & 0xFF) << 16) | ((y & 0xFF) << 8) | ((x ^ y) & 0xFF));
		final fresh = () -> { final b = new BitmapData(SIZE, SIZE, true, 0); pattern.position = 0; b.setPixels(rect, pattern); b; };
		final ct = new ColorTransform(0.8, 1.1, 0.5, 0.9, 12, -20, 40, 5);

		row("fillRect", () -> fresh(), b -> b.fillRect(rect, 0x8060A0E0), b -> {
			final straight = BitmapData.__argbToFlight(0x8060A0E0, false);
			final stored = BitmapStorage.isPremultiplied(b.__bitmap) ? BitmapData.__premultiplyNativePixel(straight) : straight;
			final bytes = Bytes.alloc(SIZE * SIZE * 4);
			final word = ((stored & 0xFF) << 24) | (((stored >>> 8) & 0xFF) << 16) | (((stored >>> 16) & 0xFF) << 8) | ((stored >>> 24) & 0xFF);
			for (i in 0...SIZE * SIZE) bytes.setInt32(i * 4, word);
			BitmapStorage.writeRegion(b.__bitmap, rect, bytes);
		}, "Flight fill (no overlay)", "Haxe loop + write");

		final source = fresh();
		row("copyPixels", () -> new BitmapData(SIZE, SIZE, true, 0), b -> b.copyPixels(source, rect, new Point()),
			b -> BitmapStorage.writeRegion(b.__bitmap, rect, BitmapStorage.readRegion(source.__bitmap, 0, 0, SIZE, SIZE)),
			"shipped (Flight read + write)", "Flight read + write");

		row("colorTransform", () -> fresh(), b -> b.colorTransform(rect, ct), b -> {
			final bytes = BitmapStorage.readRegion(b.__bitmap, 0, 0, SIZE, SIZE);
			final m = [ct.redMultiplier, ct.greenMultiplier, ct.blueMultiplier, ct.alphaMultiplier];
			final o = [ct.redOffset, ct.greenOffset, ct.blueOffset, ct.alphaOffset];
			for (i in 0...SIZE * SIZE)
			{
				final at = i * 4;
				final a = bytes.get(at + 3);
				final na = clamp(Math.round(a * m[3] + o[3]));
				for (c in 0...3)
				{
					final straight = a == 0 ? 0 : a == 255 ? bytes.get(at + c) : BitmapData.__unpremultiplyComponent(bytes.get(at + c), a);
					final value = clamp(Math.round(straight * m[c] + o[c]));
					bytes.set(at + c, BitmapData.__premultiplyComponent(value, na));
				}
				bytes.set(at + 3, na);
			}
			BitmapStorage.writeRegion(b.__bitmap, rect, bytes);
		}, "overlay scale-bias", "Haxe loop");

		row("colorTransform", () -> fresh(), b -> b.colorTransform(rect, ct), b -> {
			// The same rule through tables: one per straight channel, one for unpremultiplying.
			final bytes = BitmapStorage.readRegion(b.__bitmap, 0, 0, SIZE, SIZE);
			final tables = [for (c in 0...4) { final m = [ct.redMultiplier, ct.greenMultiplier, ct.blueMultiplier, ct.alphaMultiplier][c];
				final o = [ct.redOffset, ct.greenOffset, ct.blueOffset, ct.alphaOffset][c];
				final t = Bytes.alloc(256); for (v in 0...256) t.set(v, clamp(Math.round(v * m + o))); t; }];
			final red = tables[0], green = tables[1], blue = tables[2], alpha = tables[3];
			final unpremultiply = Bytes.alloc(65536);
			for (a in 1...255) for (v in 0...256) unpremultiply.set((a << 8) | v, BitmapData.__unpremultiplyComponent(v, a));
			for (v in 0...256) unpremultiply.set((255 << 8) | v, v);
			var at = 0;
			final end = SIZE * SIZE * 4;
			while (at < end)
			{
				final a = bytes.get(at + 3);
				final row = a << 8;
				final na = alpha.get(a);
				var r = red.get(unpremultiply.get(row | bytes.get(at)));
				var g = green.get(unpremultiply.get(row | bytes.get(at + 1)));
				var bl = blue.get(unpremultiply.get(row | bytes.get(at + 2)));
				if (na == 0) r = g = bl = 0;
				else if (na != 255)
				{
					final k = lime._internal.flight.PixelAlpha.multiplier16(na);
					r = (r * k) >> 16;
					g = (g * k) >> 16;
					bl = (bl * k) >> 16;
				}
				bytes.set(at, r);
				bytes.set(at + 1, g);
				bytes.set(at + 2, bl);
				bytes.set(at + 3, na);
				at += 4;
			}
			BitmapStorage.writeRegion(b.__bitmap, rect, bytes);
		}, "overlay scale-bias (again)", "Haxe tables (tuned)");

		// The overlay threshold (not Flash-exact) was deleted; its recorded timings stay in flight-adapter-triage.md.
		timeFresh("threshold", "Haxe (shipped)", () -> new BitmapData(SIZE, SIZE, true, 0),
			b -> b.threshold(source, rect, new Point(), ">", 0x80000000, 0xFF00FF00, 0xFF000000, true));

		var got:ByteArray = null;
		time("getPixels", "shipped (bulk Flight read + Haxe convert)", () -> got = source.getPixels(rect));
		var bulk:Bytes = null;
		time("getPixels", "Flight read + Haxe convert", () -> {
			final bytes = BitmapStorage.readRegion(source.__bitmap, 0, 0, SIZE, SIZE);
			final premultiplied = BitmapStorage.isPremultiplied(source.__bitmap);
			bulk = Bytes.alloc(SIZE * SIZE * 4);
			for (i in 0...SIZE * SIZE)
			{
				final at = i * 4;
				final argb = BitmapData.__flightToArgb((bytes.get(at) << 24) | (bytes.get(at + 1) << 16) | (bytes.get(at + 2) << 8) | bytes.get(at + 3), premultiplied);
				bulk.set(at, argb >>> 24); bulk.set(at + 1, (argb >>> 16) & 0xFF); bulk.set(at + 2, (argb >>> 8) & 0xFF); bulk.set(at + 3, argb & 0xFF);
			}
		});
		var differ = 0;
		for (i in 0...SIZE * SIZE * 4) if (got[i] != bulk.get(i)) differ++;
		Sys.println('getPixels mismatched bytes $differ');

		final a = new BitmapData(SIZE, SIZE, true, 0), b = new BitmapData(SIZE, SIZE, true, 0);
		time("setPixels", "shipped (Haxe convert + bulk Flight write)", () -> { pattern.position = 0; a.setPixels(rect, pattern); });
		time("setPixels", "Haxe convert + Flight write", () -> {
			final premultiplied = BitmapStorage.isPremultiplied(b.__bitmap);
			final bytes = Bytes.alloc(SIZE * SIZE * 4);
			pattern.position = 0;
			for (i in 0...SIZE * SIZE)
			{
				final at = i * 4;
				final argb = pattern.readUnsignedInt();
				final stored = BitmapData.__argbToFlight(argb, premultiplied);
				bytes.set(at, stored >>> 24); bytes.set(at + 1, (stored >>> 16) & 0xFF); bytes.set(at + 2, (stored >>> 8) & 0xFF); bytes.set(at + 3, stored & 0xFF);
			}
			BitmapStorage.writeRegion(b.__bitmap, rect, bytes);
		});
		Sys.println('setPixels mismatched pixels ${mismatch(a, b)}');

		// Straight and premultiplied transfers: the overlay rows against Haxe tables over one Flight read and write.
		final straightRows = Bytes.alloc(65536);
		for (alpha in 0...256) for (value in 0...256)
			straightRows.set((alpha << 8) | value, alpha == 0 || alpha == 255 ? value : BitmapData.__unpremultiplyComponent(value, alpha));
		final premultiplyScale = [for (alpha in 0...256) lime._internal.flight.PixelAlpha.multiplier16(alpha)];
		final straightA = BitmapStorage.create(SIZE, SIZE, 0), straightB = BitmapStorage.create(SIZE, SIZE, 0);
		time("transfer straight", "overlay", () -> {
			final s = NativeBitmapOperations.createBitmapRegion(source.__bitmap, 0, 0, SIZE, SIZE);
			NativeBitmapOperations.tryTransferBitmapPixels(NativeBitmapOperations.createBitmapRegion(straightA, 0, 0, SIZE, SIZE), s, "straight");
		});
		time("transfer straight", "Haxe tables", () -> {
			final bytes = BitmapStorage.readRegion(source.__bitmap, 0, 0, SIZE, SIZE);
			var at = 0;
			final end = SIZE * SIZE * 4;
			while (at < end)
			{
				final row = bytes.get(at + 3) << 8;
				bytes.set(at, straightRows.get(row | bytes.get(at)));
				bytes.set(at + 1, straightRows.get(row | bytes.get(at + 1)));
				bytes.set(at + 2, straightRows.get(row | bytes.get(at + 2)));
				at += 4;
			}
			BitmapStorage.writeRegion(straightB, rect, bytes);
		});
		final straightBytesA = BitmapStorage.readRegion(straightA, 0, 0, SIZE, SIZE), straightBytesB = BitmapStorage.readRegion(straightB, 0, 0, SIZE, SIZE);
		var straightDiffer = 0;
		for (i in 0...SIZE * SIZE * 4) if (straightBytesA.get(i) != straightBytesB.get(i)) straightDiffer++;
		Sys.println('transfer straight mismatched bytes $straightDiffer');

		final premultipliedA = new BitmapData(SIZE, SIZE, true, 0), premultipliedB = new BitmapData(SIZE, SIZE, true, 0);
		time("transfer premultiplied", "overlay", () -> {
			NativeBitmapOperations.tryTransferBitmapPixels(NativeBitmapOperations.createBitmapRegion(premultipliedA.__bitmap, 0, 0, SIZE, SIZE),
				NativeBitmapOperations.createBitmapRegion(straightA, 0, 0, SIZE, SIZE), "premultiplied");
		});
		time("transfer premultiplied", "Haxe multipliers", () -> {
			final bytes = BitmapStorage.readRegion(straightA, 0, 0, SIZE, SIZE);
			var at = 0;
			final end = SIZE * SIZE * 4;
			while (at < end)
			{
				final alpha = bytes.get(at + 3);
				if (alpha != 255)
				{
					final scale = premultiplyScale[alpha];
					bytes.set(at, (bytes.get(at) * scale) >> 16);
					bytes.set(at + 1, (bytes.get(at + 1) * scale) >> 16);
					bytes.set(at + 2, (bytes.get(at + 2) * scale) >> 16);
				}
				at += 4;
			}
			BitmapStorage.writeRegion(premultipliedB.__bitmap, rect, bytes);
		});
		Sys.println('transfer premultiplied mismatched pixels ${mismatch(premultipliedA, premultipliedB)}');
		// CPU filter passes (Haxe over one Flight read and write; blur and convolution kernels are Flight effects).
		final point = new Point();
		for (entry in [
			{name: "GlowFilter", filter: (new openfl.filters.GlowFilter(0xFF0000, 1, 8, 8, 2, 1):openfl.filters.BitmapFilter)},
			{name: "GlowFilter inner", filter: (new openfl.filters.GlowFilter(0xFF0000, 1, 8, 8, 2, 1, true):openfl.filters.BitmapFilter)},
			{name: "BevelFilter", filter: (new openfl.filters.BevelFilter(4, 45, 0xFFFFFF, 1, 0, 1, 8, 8, 1, 1):openfl.filters.BitmapFilter)},
			{name: "ConvolutionFilter 3x3", filter: (new openfl.filters.ConvolutionFilter(3, 3, [0, -1, 0, -1, 5, -1, 0, -1, 0]):openfl.filters.BitmapFilter)},
			{name: "DropShadowFilter", filter: (new openfl.filters.DropShadowFilter(4, 45, 0, 1, 8, 8, 1, 1):openfl.filters.BitmapFilter)}
		])
			timeFresh("applyFilter " + entry.name, "shipped", () -> new BitmapData(SIZE, SIZE, true, 0), b -> b.applyFilter(source, rect, point, entry.filter));
		Sys.println("PASS bitmap ops bench");
		window.close();
	}

	static function row(name:String, create:Void->BitmapData, shipped:BitmapData->Void, other:BitmapData->Void, shippedLabel:String, otherLabel:String):Void
	{
		timeFresh(name, shippedLabel, create, shipped);
		timeFresh(name, otherLabel, create, other);
		final x = create(), y = create();
		shipped(x);
		other(y);
		Sys.println('$name mismatched pixels ${mismatch(x, y)}');
	}

	static function time(name:String, label:String, work:Void->Void):Void
	{
		work();
		final samples = [];
		for (_ in 0...5)
		{
			final start = haxe.Timer.stamp();
			work();
			samples.push((haxe.Timer.stamp() - start) * 1000);
		}
		samples.sort(Reflect.compare);
		Sys.println('$name | $label | median ${Math.round(samples[2] * 100) / 100} ms');
	}

	static function timeFresh(name:String, label:String, create:Void->BitmapData, work:BitmapData->Void):Void
	{
		final samples = [];
		for (_ in 0...6)
		{
			final target = create();
			final start = haxe.Timer.stamp();
			work(target);
			samples.push((haxe.Timer.stamp() - start) * 1000);
		}
		samples.shift();
		samples.sort(Reflect.compare);
		Sys.println('$name | $label | median ${Math.round(samples[2] * 100) / 100} ms');
	}

	static function mismatch(a:BitmapData, b:BitmapData):Int
	{
		final x = BitmapStorage.readRegion(a.__bitmap, 0, 0, SIZE, SIZE), y = BitmapStorage.readRegion(b.__bitmap, 0, 0, SIZE, SIZE);
		var count = 0;
		for (i in 0...SIZE * SIZE) if (x.getInt32(i * 4) != y.getInt32(i * 4)) { if (count == 0) Sys.println('  first difference at ' + i + ': ' + StringTools.hex(x.getInt32(i * 4), 8) + ' vs ' + StringTools.hex(y.getInt32(i * 4), 8)); count++; }
		return count;
	}

	static inline function clamp(value:Float):Int return Std.int(value < 0 ? 0 : value > 255 ? 255 : value);
}
