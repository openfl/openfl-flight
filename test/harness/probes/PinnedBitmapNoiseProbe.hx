import flight.Bitmap as FlightBitmap;
import openfl.display.BitmapData;
import openfl.display.BitmapDataChannel;

/** Separates noise generation/storage from the Dynamic return of compare(). */
@:access(openfl.display.BitmapData)
class PinnedBitmapNoiseProbe {
	static function main():Void {
		var first = new BitmapData(8, 4, true, 0);
		first.noise(12345, 20, 200, BitmapDataChannel.RED | BitmapDataChannel.ALPHA);
		var before = pixels(first);
		var same = new BitmapData(8, 4, true, 0);
		same.noise(12345, 20, 200, BitmapDataChannel.RED | BitmapDataChannel.ALPHA);
		var different = new BitmapData(8, 4, true, 0);
		different.noise(54321, 20, 200, BitmapDataChannel.RED | BitmapDataChannel.ALPHA);
		var pixelDifferences = differences(pixels(first), pixels(different));
		var storedByteDifferences = byteDifferences(first.__bitmap, different.__bitmap);
		var straightFirst = BitmapData.__toStraightBitmap(first);
		var straightDifferent = BitmapData.__toStraightBitmap(different);
		var straightByteDifferences = byteDifferences(straightFirst, straightDifferent);
		check(differences(before, pixels(first)) == 0, "writing another bitmap does not change the first");
		check(pixelDifferences > 0 && storedByteDifferences > 0 && straightByteDifferences > 0,
			"different seeds produce different pixels and RGBA buffers");
		check(FlightBitmap.compareBitmap(straightFirst, straightDifferent) != null, "Flight returns a difference bitmap");
		var comparison:Dynamic = first.compare(different);
		check(Std.isOfType(comparison, BitmapData), "OpenFL compare returns a difference BitmapData");
		var identical:Dynamic = first.compare(same);
		check(Type.typeof(identical) == TInt && (identical : Int) == 0, "identical noise returns integer zero");
		Sys.println(haxe.Json.stringify({pixelDifferences: pixelDifferences, storedByteDifferences: storedByteDifferences,
			straightByteDifferences: straightByteDifferences, adapterResultIsBitmap: Std.isOfType(comparison, BitmapData),
			mixedNumericCheck: comparison != 0}));
	}

	static function pixels(bitmap:BitmapData):Array<Int> {
		return [for (y in 0...bitmap.height) for (x in 0...bitmap.width) bitmap.getPixel32(x, y)];
	}

	static function differences(first:Array<Int>, second:Array<Int>):Int {
		var count = 0;
		for (i in 0...first.length) if (first[i] != second[i]) count++;
		return count;
	}

	static function byteDifferences(first:flight.types.Bitmap, second:flight.types.Bitmap):Int {
		var count = 0;
		for (i in 0...first.data.length) if (first.data[i] != second.data[i]) count++;
		return count;
	}

	static function check(ok:Bool, message:String):Void {
		if (!ok) throw message;
	}
}
