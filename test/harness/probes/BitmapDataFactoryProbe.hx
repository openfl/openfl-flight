import haxe.crypto.Base64;
import openfl.display.BitmapData;
import openfl.display.PNGEncoderOptions;

/** Run on a native target with a dedicated writable scratch directory. **/
class BitmapDataFactoryProbe
{
	static function main():Void
	{
		#if harness_capture
		harness.CaptureProvenance.requireReference();
		#end
		final args = Sys.args();
		if (args.length != 1) throw "Pass a writable scratch directory.";
		final path = haxe.io.Path.join([args[0], "bitmap-factory.png"]);
		if (sys.FileSystem.exists(path)) throw "The scratch directory already contains bitmap-factory.png.";

		final original = new BitmapData(2, 1, true, 0);
		original.setPixel32(0, 0, 0xFF102040);
		original.setPixel32(1, 0, 0x80008000);
		final png = original.encode(original.rect, new PNGEncoderOptions());
		original.dispose();

		check(BitmapData.fromBytes(png), "fromBytes");
		final bytes:haxe.io.Bytes = png;
		check(BitmapData.fromBase64(Base64.encode(bytes), "image/png"), "fromBase64");
		sys.io.File.saveBytes(path, bytes);
		final fromDisk = BitmapData.fromFile(path);
		sys.FileSystem.deleteFile(path);
		check(fromDisk, "fromFile");
		if (BitmapData.fromFile(path) != null) throw "Loading a missing image should return null.";
		Sys.println("PASS BitmapData synchronous factories");
	}

	static function check(bitmap:BitmapData, factory:String):Void
	{
		if (bitmap == null || bitmap.width != 2 || bitmap.height != 1 || bitmap.getPixel32(0, 0) != 0xFF102040
			|| bitmap.getPixel32(1, 0) != 0x80008000)
			throw 'Unexpected BitmapData pixels from $factory.';
		bitmap.dispose();
	}
}
