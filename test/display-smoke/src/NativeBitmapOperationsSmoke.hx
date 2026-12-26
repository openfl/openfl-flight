import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.BlendMode;
import openfl.display._internal.BitmapStorage;
import openfl.display._internal.NativeBitmapOperations as Operations;
import lime._internal.flight.NativeImageCodecs;
import openfl.filters.BevelFilter;
import openfl.filters.BitmapFilter;
import openfl.filters.BlurFilter;
import openfl.filters.DropShadowFilter;
import openfl.filters.GlowFilter;
import openfl.geom.ColorTransform;
import openfl.geom.Matrix;
import openfl.geom.Point;
import openfl.geom.Rectangle;

class NativeBitmapOperationsSmoke
{
	static function main():Void
	{
		final source = BitmapStorage.create(2, 2, 0x203040FF);
		final dest = BitmapStorage.create(2, 2, 0);
		BitmapStorage.write(source, 1, 0, 0x805040FF);

		// Flight's direct calls, such as its colour scale-bias, take a region's size explicitly
		final input = Operations.createBitmapRegion(source, 0, 0, 2, 2);
		final output = Operations.createBitmapRegion(dest, 0, 0, 2, 2);
		Operations.copyBitmapPixels(output, input, false);
		if (!Operations.equalBitmaps(source, dest)) throw "The copy did not update the shared destination bitmap.";

		final bounds = Operations.getBitmapColorBoundsRectangle(input, 0xFFFFFFFF, 0x805040FF, true);
		if (bounds == null || !bounds.equals(new Rectangle(1, 0, 1, 1))) throw "The color bounds did not match the changed pixel.";
		final bins = Operations.getBitmapHistogram(input);
		if (bins.red[0x20] != 3 || bins.red[0x80] != 1 || bins.alpha[0xFF] != 4) throw "Incorrect channel histogram.";

		Operations.transformBitmap(output, input, [1, 0, 0, 1, 1, 0], "transparent", "nearest");
		if (BitmapStorage.read(dest, 0, 0) != 0x805040FF || BitmapStorage.read(dest, 1, 0) != 0)
			throw "The affine copy sampled the wrong pixels.";

		Operations.copyBitmapChannel(output, 1, input, 0);
		if (BitmapStorage.read(dest, 0, 0) != 0x802040FF) throw "The channel copy did not preserve the other channels.";

		Operations.applyBitmapColorScaleBias(output, input, {
			redScale: 1, greenScale: 1, blueScale: 1, alphaScale: 1,
			redBias: 16 / 255, greenBias: 0, blueBias: 0, alphaBias: 0
		});
		if (BitmapStorage.read(dest, 0, 0) != 0x303040FF) throw "The color transform did not apply its offset.";

		// The composite below starts from the source pixels (the removed displacement op used to restore them).
		Operations.copyBitmapPixels(output, input, false);
		if (!Operations.equalBitmaps(source, dest)) throw "The copy did not restore the source pixels.";

		Operations.compositeBitmapRegion(output, input, "Add");
		if (BitmapStorage.read(dest, 0, 0) != 0x406080FF) throw "The additive composite produced the wrong color.";
		Operations.mergeBitmap(output, input, 1, 0, 0, 0);
		if (BitmapStorage.read(dest, 0, 0) != 0x206080FF) throw "The merge changed channels with a zero multiplier.";

		final png = Operations.encodeBitmap(source, "png", 1);
		final decoded = NativeImageCodecs.decode(png, "image/png");
		if (decoded == null || decoded.width != 2 || decoded.height != 2 || decoded.pixels.get(4) != 0x80)
			throw "The PNG encoder did not round-trip the bitmap.";
		final jpeg = Operations.encodeBitmap(source, "jpeg", 0.8);
		if (jpeg == null || jpeg.length < 2 || jpeg.get(0) != 0xFF || jpeg.get(1) != 0xD8) throw "Invalid JPEG output.";

		BitmapStorage.dispose(source);
		BitmapStorage.dispose(dest);
		checkBitmapDrawBlend();
		checkTranslatedBitmapDraw();
		checkScaledBitmapDraw();
		checkSmoothedBitmapDraw();
		checkBitmapCopyRegions();
		#if openfl_flight_desktop_bitmap_version
		checkRepeatedFullFill();
		#end
		checkBitmapFilters();
		Sys.println("PASS native BitmapData pixel operations and image encoding");
	}

	#if openfl_flight_desktop_bitmap_version
	private static function checkRepeatedFullFill():Void
	{
		final bitmap = new BitmapData(8, 4, true, 0);
		final color = 0xFF214365;
		bitmap.fillRect(bitmap.rect, color);
		final version = @:privateAccess Operations.getVersion(bitmap.__bitmap);
		bitmap.fillRect(bitmap.rect, color);
		if ((@:privateAccess Operations.getVersion(bitmap.__bitmap)) != version)
			throw "Repeating a full bitmap fill invalidated its texture.";
		bitmap.setPixel32(2, 1, 0xFF102030);
		bitmap.fillRect(bitmap.rect, color);
		if (bitmap.getPixel32(2, 1) != color)
			throw "A full bitmap fill skipped a changed pixel.";
		bitmap.dispose();
	}
	#end

	private static function checkBitmapDrawBlend():Void
	{
		final source = new BitmapData(2, 1, true, 0);
		source.setPixel32(0, 0, 0xFFFFFFFF);
		final target = new BitmapData(2, 1, true, 0xFF00FF00);
		final tint = new ColorTransform(0, 0, 0, 1);
		target.draw(source, null, tint);
		if (target.getPixel32(0, 0) != 0xFF000000 || target.getPixel32(1, 0) != 0xFF00FF00)
			throw "The default BitmapData draw blend must paint opaque pixels and preserve transparent pixels.";
		target.fillRect(target.rect, 0xFF00FF00);
		target.draw(source, null, tint, BlendMode.ADD);
		if (target.getPixel32(0, 0) != 0xFF00FF00)
			throw "An explicit additive BitmapData draw must preserve the destination under black pixels.";

		final translated = new BitmapData(8, 2, true, 0);
		translated.setPixel32(7, 1, 0x07B66D24);
		final untouched = translated.getPixel32(7, 1);
		translated.draw(source, new Matrix(1, 0, 0, 1, 2.25, 0), tint);
		if (translated.getPixel32(2, 0) != 0xFF000000 || translated.getPixel32(7, 1) != untouched)
			throw "A tinted fractional BitmapData draw must preserve translucent pixels outside its footprint.";
		translated.dispose();
		target.dispose();
		source.dispose();
	}

	private static function checkTranslatedBitmapDraw():Void
	{
		final source = new BitmapData(3, 1, true, 0xFF204080);
		source.setPixel32(1, 0, 0xFF80A040);
		final target = new BitmapData(4, 2, true, 0xC9040103);
		final background = target.getPixel32(3, 1);
		target.draw(source, new Matrix(1, 0, 0, 1, -1, 1), null, BlendMode.NORMAL, new Rectangle(0, 0, 1, 2), true);
		if (target.getPixel32(0, 1) != 0xFF80A040 || target.getPixel32(0, 0) != background || target.getPixel32(1, 1) != background)
			throw "A clipped translated BitmapData draw must sample the matching source pixel.";

		source.setPixel32(2, 0, 0xFF202020);
		source.draw(source, new Matrix(1, 0, 0, 1, 1, 0));
		if (source.getPixel32(1, 0) != 0xFF204080 || source.getPixel32(2, 0) != 0xFF80A040)
			throw "An overlapping translated BitmapData draw must use the original source pixels.";
		target.dispose();
		source.dispose();
	}

	private static function checkScaledBitmapDraw():Void
	{
		final colors = [0xFFFF0000, 0xFF00FF00, 0xFF0000FF];
		final source = new BitmapData(colors.length, 1, true, 0);
		for (index in 0...colors.length) source.setPixel32(index, 0, colors[index]);
		final target = new BitmapData(12, 3, true, 0);
		target.draw(source, new Matrix(4, 0, 0, 3));
		for (y in 0...target.height)
			for (x in 0...target.width)
				if (target.getPixel32(x, y) != colors[Std.int(x / 4)])
					throw "A scaled BitmapData draw must paint every destination pixel from its source column.";

		target.fillRect(target.rect, 0);
		target.draw(source, new Matrix(-4, 0, 0, 3, target.width));
		for (y in 0...target.height)
			for (x in 0...target.width)
				if (target.getPixel32(x, y) != colors[colors.length - 1 - Std.int(x / 4)])
					throw "A reflected BitmapData draw must sample the mirrored source columns.";
		target.dispose();
		source.dispose();
	}

	private static function checkSmoothedBitmapDraw():Void
	{
		final source = new BitmapData(4, 4, true, 0xFF2864A0);
		final target = new BitmapData(12, 9, true, 0x7F706545);
		final background = target.getPixel32(11, 8);
		final matrix = new Matrix();
		matrix.rotate(Math.PI / 6);
		matrix.translate(5, 1);
		target.draw(source, matrix, null, null, new Rectangle(4, 2, 8, 7), true);
		if (target.getPixel32(5, 3) != 0xFF2864A0 || target.getPixel32(11, 8) != background)
			throw "A smoothed rotated BitmapData draw must sample the source and preserve distant translucent pixels.";
		target.dispose();
		source.dispose();
	}

	private static function checkBitmapCopyRegions():Void
	{
		final source = new BitmapData(2, 1, true, 0x80FF0000);
		final opaque = new BitmapData(3, 1, false, 0xFF00FF00);
		opaque.copyPixels(source, source.rect, new Point(1, 0));
		if (opaque.getPixel32(0, 0) != 0xFF00FF00 || opaque.getPixel32(1, 0) != 0xFF807F00 || opaque.getPixel32(2, 0) != 0xFF807F00)
			throw "Copying a transparent region into an opaque bitmap must blend only the destination rectangle.";

		final overlapping = new BitmapData(3, 1, true, 0xFF0000FF);
		overlapping.setPixel32(0, 0, 0xFFFF0000);
		overlapping.setPixel32(1, 0, 0x8000FF00);
		overlapping.copyPixels(overlapping, new Rectangle(0, 0, 2, 1), new Point(1, 0), null, null, true);
		if (overlapping.getPixel32(1, 0) != 0xFFFF0000 || overlapping.getPixel32(2, 0) != 0xFF00807F)
			throw "An overlapping bitmap copy must blend with the original source pixels.";

		final raw = new BitmapData(4, 2, true, 0);
		raw.setPixel32(0, 0, 0x80FF0000);
		raw.setPixel32(1, 0, 0x8000FF00);
		raw.setPixel32(2, 0, 0x800000FF);
		raw.copyPixels(raw, new Rectangle(0, 0, 3, 1), new Point(1, 0));
		if (raw.getPixel32(1, 0) != 0x80FF0000 || raw.getPixel32(2, 0) != 0x8000FF00 || raw.getPixel32(3, 0) != 0x800000FF
			|| raw.getPixel32(1, 1) != 0)
			throw "A raw overlapping bitmap copy must preserve the original source bytes.";

		final dimmer = new BitmapData(2, 1, true, 0x80000000);
		final dimmed = new BitmapData(2, 1, true, 0xFFBA8C5E);
		dimmed.setPixel32(1, 0, 0xFFFFFFFF);
		dimmed.copyPixels(dimmer, dimmer.rect, new Point(), null, null, true);
		if (dimmed.getPixel32(0, 0) != 0xFF5D462F || dimmed.getPixel32(1, 0) != 0xFF7F7F7F)
			throw "A translucent black copy must dim opaque pixels and preserve their alpha.";
		source.dispose();
		opaque.dispose();
		overlapping.dispose();
		raw.dispose();
		dimmer.dispose();
		dimmed.dispose();
	}

	private static function checkBitmapFilters():Void
	{
		final image = new BitmapData(5, 5, true, 0);
		image.setPixel32(1, 1, 0x80402010);
		image.setPixel32(2, 2, 0xFFFFFFFF);
		image.setPixel32(3, 3, 0xFF102040);
		final sprite = new Bitmap(image, null, true);
		if (Reflect.field(sprite, "smoothing") != true) throw "Bitmap smoothing was missing from native reflection.";
		Reflect.setField(sprite, "smoothing", false);
		if (sprite.smoothing) throw "The native Bitmap smoothing field ignored a reflected write.";

		final cases:Array<{filter:BitmapFilter, corner:Int, center:Int}> = [
			{filter: new BlurFilter(2, 2, 1), corner: 0x0E371200, center: 0x38898D9F},
			// Flash's inner bevel leaves the transparent corner alone (filters/properties records the same pixels);
			// OpenFL 9.5.2 only blurred
			{filter: new BevelFilter(0, 0, 0xFFFFFF, 1, 0, 1, 2, 2, 1, 1), corner: 0x00000000, center: 0xFFFFFFFF},
			{filter: new GlowFilter(0x336699, 0.5, 2, 2, 1, 1), corner: 0x07246D92, center: 0xFFFFFFFF},
			{filter: new DropShadowFilter(1, 0, 0x336699, 0.5, 2, 2, 1, 1), corner: 0x00000000, center: 0xFFFFFFFF}
		];
		for (entry in cases)
		{
			final filtered = image.clone();
			filtered.applyFilter(filtered, filtered.rect, new Point(), entry.filter);
			if (filtered.getPixel32(0, 0) != entry.corner || filtered.getPixel32(2, 2) != entry.center)
				throw 'Incorrect native bitmap filter pixels for ${Type.getClassName(Type.getClass(entry.filter))}: corner '
					+ StringTools.hex(filtered.getPixel32(0, 0), 8) + ' and center ' + StringTools.hex(filtered.getPixel32(2, 2), 8) + ', expected '
					+ StringTools.hex(entry.corner, 8) + ' and ' + StringTools.hex(entry.center, 8) + '.';
			filtered.dispose();
		}
		image.dispose();
	}
}
