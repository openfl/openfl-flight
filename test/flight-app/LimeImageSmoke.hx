import lime.graphics.Image;
import lime.math.Rectangle;
import lime.math.Vector2;

class LimeImageSmoke
{
	static function main():Void
	{
		final source = new Image(null, 0, 0, 4, 2, 0x214263FF, DATA);
		final alias = new Image(source.buffer, 1, 1, 2, 1, null, DATA);
		final sourceVersion = source.version;
		final aliasVersion = alias.version;
		alias.setPixel32(0, 0, 0xA08060FF);
		if (source.getPixel32(1, 1) != 0xA08060FF || source.version != sourceVersion || alias.version != aliasVersion + 1)
			throw "Offset images must share pixels and maintain independent versions.";

		final independent = alias.clone();
		alias.setPixel32(0, 0, 0x010203FF);
		if (independent.getPixel32(0, 0) != 0xA08060FF || independent.version != aliasVersion + 1)
			throw "Cloning must copy pixels and preserve the source version.";

		final destination = new Image(null, 0, 0, 4, 2, 0x112233FF, DATA);
		destination.copyPixels(independent, new Rectangle(0, 0, 2, 1), new Vector2(0, 1));
		destination.copyChannel(source, new Rectangle(1, 1, 1, 1), new Vector2(0, 0), RED, GREEN);
		destination.floodFill(0, 0, 0x235689FF);
		destination.format = BGRA32;
		if (destination.getPixels(destination.rect, RGBA32).toHex() != "110133ff112233ff112233ff112233ffa08060ff214263ff112233ff112233ff")
			throw "Pixel operations disagreed with the Lime 8.3.2 capture.";
		final bmp = destination.encode(BMP);
		final bmpHex = "424d4e0000000000000036000000280000000400000002000000010018000000000018000000302e0000302e00000000000000000000"
			+ "6080a0634221332211332211330111332211332211332211";
		if (bmp == null || bmp.toHex() != bmpHex)
			throw "BMP bytes disagreed with the Lime 8.3.2 capture.";
		destination.resize(3, 1);
		if (destination.getPixels(destination.rect, RGBA32).toHex() != "4d3e49ff152a3fff112233ff")
			throw "Resampled pixels disagreed with the Lime 8.3.2 capture.";
		trace("PASS Lime Image shared views, format conversion, resize and BMP encoding");
	}
}
